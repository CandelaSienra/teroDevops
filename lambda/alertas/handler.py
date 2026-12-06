"""Lambda de alertas de Tero (#25).

Recibe el cambio de estado de una alarma de CloudWatch (a través del tema SNS
"alarmas"), busca en CloudWatch Logs los errores recientes de la tienda y
publica un aviso con ese contexto en el tema SNS "avisos" (llega por mail).
"""

import json
import os
import time

import boto3

MAX_ERRORES = 10
MAX_LARGO_LINEA = 300
TITULOS = {"ALARM": "ALARMA", "OK": "RESUELTO"}


def leer_alarma(evento):
    """Saca del evento de SNS el mensaje de la alarma (viene como texto JSON)."""
    mensaje = evento["Records"][0]["Sns"]["Message"]
    return json.loads(mensaje)


def filtrar_errores(eventos_de_log, namespace):
    """Se queda con los errores de los pods del namespace de la tienda.

    Fluent Bit guarda cada línea como JSON: el texto en "log" y de qué
    contenedor y namespace vino, en "kubernetes".
    """
    errores = []
    for evento in eventos_de_log:
        try:
            registro = json.loads(evento["message"])
        except (ValueError, KeyError):
            continue
        kubernetes = registro.get("kubernetes", {})
        if kubernetes.get("namespace_name") != namespace:
            continue
        texto = str(registro.get("log", "")).strip()
        errores.append(
            {
                "servicio": kubernetes.get("container_name", "desconocido"),
                "mensaje": texto[:MAX_LARGO_LINEA],
            }
        )
    return errores[-MAX_ERRORES:]


def armar_aviso(alarma, errores, dashboard_url):
    """Arma el asunto y el texto del mail."""
    estado = alarma.get("NewStateValue", "?")
    nombre = alarma.get("AlarmName", "alarma sin nombre")
    asunto = f"[{TITULOS.get(estado, estado)}] {nombre}"[:100]

    lineas = [
        f"Alarma: {nombre}",
        f"Estado: {alarma.get('OldStateValue', '?')} -> {estado}",
        f"Cuándo: {alarma.get('StateChangeTime', '?')}",
        f"Motivo: {alarma.get('NewStateReason', '?')}",
        f"Qué significa y qué hacer: {alarma.get('AlarmDescription', '-')}",
        f"Dashboard: {dashboard_url}",
        "",
    ]
    if estado == "ALARM":
        if errores:
            lineas.append(f"Últimos errores en los logs de la tienda ({len(errores)}):")
            lineas += [f"- [{e['servicio']}] {e['mensaje']}" for e in errores]
        else:
            lineas.append("No se encontraron errores en los logs de los últimos minutos.")
    return asunto, "\n".join(lineas)


def handler(evento, _contexto, logs=None, sns=None):
    """Punto de entrada de la Lambda. logs y sns se pasan solo en los tests."""
    logs = logs or boto3.client("logs")
    sns = sns or boto3.client("sns")

    alarma = leer_alarma(evento)

    errores = []
    if alarma.get("NewStateValue") == "ALARM":
        minutos = int(os.environ.get("MINUTOS_ATRAS", "15"))
        desde = int((time.time() - minutos * 60) * 1000)
        respuesta = logs.filter_log_events(
            logGroupName=os.environ["LOG_GROUP"],
            startTime=desde,
            filterPattern="?error ?Error ?ERROR",
            limit=100,
        )
        errores = filtrar_errores(respuesta.get("events", []), os.environ["APP_NAMESPACE"])

    asunto, texto = armar_aviso(alarma, errores, os.environ.get("DASHBOARD_URL", "-"))
    sns.publish(TopicArn=os.environ["AVISOS_TOPIC_ARN"], Subject=asunto, Message=texto)
    return {"estado": alarma.get("NewStateValue"), "errores": len(errores)}

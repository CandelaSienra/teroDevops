"""Tests de la Lambda de alertas: se prueban sin AWS, con clientes de mentira."""

import json

import pytest

import handler

ALARMA_ALARM = {
    "AlarmName": "tero-dev-eks-tienda-sin-pods",
    "AlarmDescription": "La tienda no tiene pods. Procedimiento: docs/runbooks/tienda-sin-pods.md",
    "OldStateValue": "OK",
    "NewStateValue": "ALARM",
    "NewStateReason": "Threshold Crossed",
    "StateChangeTime": "2026-12-06T12:00:00.000+0000",
}


def evento_sns(alarma):
    """Arma un evento como el que SNS le pasa a la Lambda."""
    return {"Records": [{"Sns": {"Message": json.dumps(alarma)}}]}


def linea_de_log(namespace, contenedor, texto):
    """Arma una línea de log como la guarda Fluent Bit."""
    registro = {
        "log": texto,
        "kubernetes": {"namespace_name": namespace, "container_name": contenedor},
    }
    return {"message": json.dumps(registro)}


class LogsFalso:
    """CloudWatch Logs de mentira: devuelve las líneas que le damos."""

    def __init__(self, eventos):
        self.eventos = eventos
        self.pedidos = []

    def filter_log_events(self, **parametros):
        self.pedidos.append(parametros)
        return {"events": self.eventos}


class SnsFalso:
    """SNS de mentira: guarda lo que se publicó."""

    def __init__(self):
        self.publicados = []

    def publish(self, **parametros):
        self.publicados.append(parametros)


@pytest.fixture(autouse=True)
def variables_de_entorno(monkeypatch):
    """Las variables de entorno que en AWS carga Terraform."""
    monkeypatch.setenv("LOG_GROUP", "/aws/containerinsights/tero-dev-eks/application")
    monkeypatch.setenv("APP_NAMESPACE", "tero")
    monkeypatch.setenv("AVISOS_TOPIC_ARN", "arn:aws:sns:us-east-1:123456789012:tero-dev-eks-avisos")
    monkeypatch.setenv("DASHBOARD_URL", "https://ejemplo/dashboard")


def test_leer_alarma_saca_el_mensaje_del_evento_de_sns():
    alarma = handler.leer_alarma(evento_sns(ALARMA_ALARM))
    assert alarma["AlarmName"] == "tero-dev-eks-tienda-sin-pods"


def test_filtrar_errores_se_queda_solo_con_el_namespace_de_la_tienda():
    eventos = [
        linea_de_log("tero", "carts", "ERROR password authentication failed"),
        linea_de_log("kube-system", "coredns", "error resolviendo nombres"),
        {"message": "esto no es JSON"},
    ]
    errores = handler.filtrar_errores(eventos, "tero")
    assert errores == [{"servicio": "carts", "mensaje": "ERROR password authentication failed"}]


def test_filtrar_errores_recorta_y_devuelve_los_mas_recientes():
    eventos = [linea_de_log("tero", "ui", f"error {i} " + "x" * 500) for i in range(15)]
    errores = handler.filtrar_errores(eventos, "tero")
    assert len(errores) == handler.MAX_ERRORES
    assert errores[-1]["mensaje"].startswith("error 14")
    assert len(errores[0]["mensaje"]) == handler.MAX_LARGO_LINEA


def test_alarma_busca_errores_y_publica_el_aviso():
    logs = LogsFalso([linea_de_log("tero", "carts", "ERROR password authentication failed")])
    sns = SnsFalso()
    resultado = handler.handler(evento_sns(ALARMA_ALARM), None, logs=logs, sns=sns)

    assert resultado == {"estado": "ALARM", "errores": 1}
    assert logs.pedidos[0]["logGroupName"] == "/aws/containerinsights/tero-dev-eks/application"
    aviso = sns.publicados[0]
    assert aviso["Subject"] == "[ALARMA] tero-dev-eks-tienda-sin-pods"
    assert "[carts] ERROR password authentication failed" in aviso["Message"]
    assert "docs/runbooks/tienda-sin-pods.md" in aviso["Message"]


def test_alarma_sin_errores_en_los_logs_lo_aclara():
    sns = SnsFalso()
    handler.handler(evento_sns(ALARMA_ALARM), None, logs=LogsFalso([]), sns=sns)
    assert "No se encontraron errores" in sns.publicados[0]["Message"]


def test_vuelta_a_ok_avisa_resuelto_sin_buscar_en_los_logs():
    alarma_ok = {**ALARMA_ALARM, "OldStateValue": "ALARM", "NewStateValue": "OK"}
    logs = LogsFalso([])
    sns = SnsFalso()
    resultado = handler.handler(evento_sns(alarma_ok), None, logs=logs, sns=sns)

    assert resultado == {"estado": "OK", "errores": 0}
    assert logs.pedidos == []
    assert sns.publicados[0]["Subject"] == "[RESUELTO] tero-dev-eks-tienda-sin-pods"

# Procedimiento: un servicio se reinicia en bucle

**Alarma:** `<cluster>-servicio-en-reinicio`
**Condición de disparo:** hay al menos 1 contenedor en `CrashLoopBackOff` en el namespace `tero` durante 2 minutos seguidos.
**Impacto:** la parte de la tienda que depende de ese servicio falla (por ejemplo, sin carts no se puede comprar).

## Diagnóstico
1. Conectarse al cluster: `aws eks update-kubeconfig --region us-east-1 --name <cluster>`
2. Encontrar el servicio: `kubectl get pods -n tero | grep -v Running`
3. Ver por qué se cae: `kubectl logs -n tero <pod> --previous`
4. Ver los eventos y el motivo de salida: `kubectl describe pod -n tero <pod> | tail -n 25`
5. Revisar el mail de la alerta: trae los últimos errores de los servicios.

## Causas frecuentes y resolución
| Qué se ve | Causa | Resolución |
|---|---|---|
| `password authentication failed` | Secret mal cargado (incidente del 04/12: `DB_PASSWORD` vacía) | Verificar el largo: `kubectl get secret tero-secrets -n tero -o jsonpath='{.data.DB_PASSWORD}' \| base64 -d \| wc -c`; corregir el secret del environment y redesplegar |
| Error de una librería al arrancar | Dependencia incompatible (incidente de carts: `opentelemetry-api` 1.46.0) | Fijar las versiones y redesplegar |
| `Reason: OOMKilled` | Se quedó sin memoria | Subir `limits.memory` del servicio en `k8s/` |
| `connection refused` a `db` | La base todavía no está lista | Esperar; si sigue, revisar el pod `db` |

## Vuelta atrás
Si el problema lo trajo un cambio reciente: revertir el PR en GitHub. El pipeline redespliega solo la imagen anterior, que ya pasó todos los controles.

## Cierre
La alarma vuelve sola a **OK** cuando no quedan contenedores en `CrashLoopBackOff` durante 2 minutos. Registrar qué pasó y qué se hizo.

# Procedimiento: la tienda no tiene pods disponibles

**Alarma:** `<cluster>-tienda-sin-pods`
**Condición de disparo:** el Service `ui` tiene menos de 1 pod corriendo durante 2 minutos seguidos (o no hay datos).
**Impacto:** los clientes no pueden entrar a la tienda (el ALB responde 503).

## Diagnóstico
1. Conectarse al cluster: `aws eks update-kubeconfig --region us-east-1 --name <cluster>`
2. Ver el estado: `kubectl get deploy,pods -n tero -l app=ui`
3. Ver los eventos del pod: `kubectl describe pod -n tero -l app=ui | tail -n 20`
4. Ver por qué se cayó: `kubectl logs -n tero deployment/ui --previous`
5. Revisar el mail de la alerta: trae los últimos errores del servicio.

## Causas frecuentes y resolución
| Qué se ve | Causa | Resolución |
|---|---|---|
| `READY 0/0` | Réplicas en 0 | `kubectl scale deployment ui -n tero --replicas=1` |
| `Pending` y `Too many pods` o `no nodes available` | Sin lugar en los nodos | `kubectl get nodes`; subir `node_desired_size` en el `.tfvars` y aplicar Terraform |
| `CrashLoopBackOff` | El servicio arranca y se cae | Ver el procedimiento `servicio-en-reinicio.md` |
| `ImagePullBackOff` | La imagen no existe en ECR | Revisar que el build del commit haya publicado la imagen |

## Cierre
La alarma vuelve sola a **OK** cuando hay al menos 1 pod corriendo 2 minutos seguidos. Registrar qué pasó y qué se hizo.

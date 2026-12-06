# ADR 0006: Lambda de alertas con el contexto de los logs (serverless)

## Contexto
La letra (punto 7.2) pide al menos un servicio serverless integrado con el resto de la arquitectura y con un propósito claro, y valora especialmente que se relacione con seguridad u observabilidad. Para observabilidad (punto 8) se definieron 2 alarmas de CloudWatch (`tienda-sin-pods` y `servicio-en-reinicio`).

El aviso de una alarma por sí solo dice que una métrica pasó un umbral, pero no qué pasó: quien lo recibe tiene que conectarse al cluster y buscar en los logs. Tero no tiene un equipo de infraestructura propio, así que las personas que operen el sistema necesitan avisos que digan dónde mirar.

## Decisión
Se usa una función AWS Lambda, `<cluster>-alertas`, suscrita al tema de SNS `<cluster>-alarmas`:

1. Cuando una alarma pasa a **ALARM**, la Lambda busca en CloudWatch Logs (log group `application` de Container Insights) los errores de los últimos 15 minutos del namespace `tero`.
2. Arma un aviso con el nombre de la alarma, el cambio de estado, el motivo, el procedimiento a seguir (`docs/runbooks/`), el link al dashboard y los últimos 10 errores encontrados.
3. Lo publica en el tema `<cluster>-avisos`, que lo envía por mail.
4. Cuando la alarma vuelve a **OK**, avisa que se resolvió.


La Lambda, su log group, la suscripción y el permiso para que SNS la ejecute se definen con Terraform (módulo `observability`), así que se crean y se destruyen con cada ambiente. El código está en `lambda/alertas`, con tests de `pytest` (100% de cobertura) que corren en el CI antes del análisis de SonarQube. X-Ray está activado para tener las trazas de cada ejecución.

### Por qué serverless
- Una alerta ocurre pocas veces y se procesa en segundos: no tiene sentido tener un servidor o un pod prendido todo el tiempo esperándola.
- No hay servidores que administrar; AWS ejecuta la función solo cuando llega un aviso y escala sola.
- Se paga por ejecución: para este volumen, el costo es prácticamente nulo.
- Se integra de forma nativa con SNS y CloudWatch.

## Alternativas consideradas
- **Suscribir el mail directamente a las alarmas, sin Lambda:** es más simple, pero el aviso no trae el contexto ni el procedimiento.
- **Un componente dentro del cluster (por ejemplo, Alertmanager):** consumiría capacidad de los nodos (ya se llegó al límite de 17 pods por nodo) y, si el cluster falla, también falla el aviso, justo cuando más se necesita. La Lambda corre fuera del cluster.
- **API Gateway** (la otra opción de la letra): sirve para exponer y proteger APIs (autenticación, rate limiting), pero no resuelve el problema de las alertas.

## Consecuencias
-  avisos que se pueden accionar enseguida, funciona aunque el cluster esté caído, costo casi nulo, el código se prueba sin AWS en cada PR.
 - En AWS Academy no se pueden crear roles: la Lambda usa el LabRole. En un entorno real se crearía un rol propio con mínimo privilegio: leer solo el log group de la tienda, publicar solo en el tema `avisos`, escribir sus propios logs y enviar trazas a X-Ray.
 - Las variables de entorno se cifran con claves administradas por AWS y no con una clave propia de KMS (excepción justificada en Semgrep: no contienen secretos).
 - La búsqueda de errores es por texto ("error"): puede traer líneas que no son errores reales o no ver errores que no usan esa palabra.
 - La suscripción por mail hay que confirmarla una vez por ambiente (protección de AWS contra spam).

# Informe de calidad y seguridad

## 1. Alcance

| | |
|---|---|
| **Fecha** | 06/12/2026 |
| **Repositorio** | `CandelaSienra/teroDevops`, rama `main` |
| **Commit analizado** | `ef0e297` (merge del PR #95) |
| **Ejecución del pipeline** | [CI #47678654113](https://github.com/CandelaSienra/teroDevops/actions/runs/47678654113), con los artefactos `reporte-semgrep` y `reporte-trivy-fs` (SARIF, retención de 30 días) |
| **Vista consolidada** | Security → Code scanning del repositorio (resultados de Semgrep y Trivy) |

Herramientas integradas en el pipeline:

| Herramienta | Tipo de análisis | Etapa |
|---|---|---|
| SonarQube Cloud | Calidad de código (fiabilidad, mantenibilidad, seguridad, cobertura, duplicación) | CI, en cada PR y en `main` |
| Semgrep | SAST | CI |
| Trivy `fs` | SCA de las dependencias | CI |
| Trivy `image` | Escaneo de cada imagen antes de publicarla en ECR | CI (build) |
| Gitleaks | Secretos en el historial de Git | CI |
| pytest + pytest-cov | Tests unitarios de la Lambda y su cobertura | CI |
| Newman (Postman) | Pruebas funcionales contra el ambiente desplegado | CD, después de cada despliegue a dev y test |

## 2. Interpretación de los resultados

El código incorporado durante la consultoría (infraestructura, pipelines, manifiestos de Kubernetes y la Lambda) pasa todos los controles: el quality gate *Sonar way* se aprueba en cada PR (sin issues nuevos, 100% de cobertura en el código nuevo y 0% de duplicación), Semgrep no tiene hallazgos fuera de las excepciones documentadas, Trivy no encuentra vulnerabilidades HIGH ni CRITICAL en las dependencias ni en las imágenes, y Gitleaks no detecta secretos. Los indicadores globales de Sonar (Security C, Reliability C y 6,7% de cobertura) reflejan sobre todo la deuda heredada del código de la aplicación, que no tenía tests ni análisis de ningún tipo. La cobertura global baja es esperable, porque hoy solo la Lambda tiene tests unitarios; los microservicios se validan con pruebas funcionales (Newman) contra el ambiente desplegado, que Sonar no mide. Los riesgos más relevantes no están en el código propio sino en la **cadena de suministro**: dependencias con vulnerabilidades MEDIUM que ya tienen parche, y Dockerfiles que instalan dependencias sin versiones bloqueadas. Por último, las pruebas en un ambiente real encontraron un problema que ningún analizador estático detectó (ver R5): el análisis estático complementa a las pruebas en ambiente, pero no las reemplaza.

## 3. Resultados por herramienta

| Herramienta | Resultado | ¿Bloquea el pipeline? |
|---|---|---|
| **SonarQube** | Gate **aprobado**. Código global: 47 issues abiertos. Seguridad: 16 (rating C), Fiabilidad: 31 (rating C, todos de severidad media), Mantenibilidad: 6 (rating A). 0 hotspots, 0% de duplicación, 6,7% de cobertura. En los últimos 30 días se cerraron 9 issues de seguridad, 8 de fiabilidad y 17 de mantenibilidad. | Sí, si el **código nuevo** tiene issues (rating menor que A), menos de 80% de cobertura, más de 3% de duplicación o hotspots sin revisar |
| **Semgrep** | 0 hallazgos activos. 11 excepciones documentadas con `nosemgrep`, cerradas en Code scanning con su justificación (9 *Won't fix*, 2 falsos positivos) | Sí, ante cualquier hallazgo |
| **Trivy fs** | 0 HIGH o CRITICAL. 19 vulnerabilidades abiertas (11 MEDIUM, 6 LOW, 2 UNKNOWN), todas con versión corregida disponible | Sí, ante HIGH o CRITICAL (salvo excepción con vencimiento en `.trivyignore`; hoy no hay ninguna) |
| **Trivy image** | 0 HIGH o CRITICAL en las 6 imágenes | Sí, antes de publicar en ECR |
| **Gitleaks** | 0 secretos en el historial | Sí |
| **pytest** | 6 tests, 100% de cobertura de `lambda/alertas/handler.py` | Sí, si falla un test o la cobertura del código nuevo es menor a 80% |
| **Newman** | Pruebas funcionales (`tests/tero.postman_collection.json`) después de cada despliegue a dev y test. En prod solo se verifica que la tienda responda, porque las pruebas crean datos | Sí, frenan la promoción al ambiente siguiente |

**Dos escalas de severidad.** En Code scanning, `uuid` aparece como *High*, pero Trivy la clasifica MEDIUM. GitHub usa el puntaje CVSS que trae el SARIF (7,5), mientras que Trivy usa la severidad que asigna el proveedor de la base de vulnerabilidades. El gate usa la de Trivy, por eso esa dependencia no bloqueó el pipeline. Es una de las recomendaciones de la sección 6.

## 4. Hallazgos significativos y decisiones

### Remediados

| # | Hallazgo | Herramienta | Cómo se remedió | Evidencia |
|---|---|---|---|---|
| R1 | `cross-spawn` 7.0.6 en checkout: CVE-2026-137199 (CRITICAL) y CVE-2026-137198 (HIGH) | Trivy fs | El gate bloqueó el pipeline. `cross-spawn` es una dependencia transitiva (la trae otra librería, no nuestro código). Se actualizó a 7.1.0 con `yarn up -R cross-spawn`, que actualiza todas sus apariciones en el `yarn.lock`. Se volvió a correr Trivy (0 hallazgos) y se cerró la excepción temporal con vencimiento que se había registrado en `.trivyignore` | PR #92, ADR 0005 |
| R2 | `cross-spawn` 7.1.0: CVE-2026-137197 (HIGH), publicada **después** de R1 | Trivy fs | Un día después de R1, el gate volvió a bloquear el PR #93 por una vulnerabilidad nueva en la misma librería, sin cambios en el código. Se actualizó con el mismo comando (quedó en 7.1.2), se verificó con Trivy localmente (0 hallazgos) y se subió como commit aparte en el mismo PR | PR #93 |
| R3 | Pods con el token de la API de Kubernetes montado sin usarlo, y sin límite de almacenamiento efímero (8 manifiestos) | SonarQube | **Token:** Kubernetes monta por defecto en cada pod una credencial para hablar con la API del clúster; nuestras apps no la usan, y si alguien comprometiera un contenedor podría usarla para moverse dentro del clúster. Se agregó `automountServiceAccountToken: false` en los 8 Deployments de la app (el agente de CloudWatch la mantiene porque sí la necesita). **Almacenamiento:** sin límite, un contenedor puede llenar el disco del nodo y hacer que Kubernetes desaloje a los demás pods. Se agregaron `requests` y `limits` de `ephemeral-storage` (64Mi y 256Mi; Postgres 256Mi y 1Gi). Verificado con Semgrep y con el despliegue en dev | PR #93 |
| R4 | Tema SNS `avisos` sin cifrado con KMS | SonarQube | Este tema lleva líneas de los logs de la aplicación. Se cifró con la clave que AWS administra para SNS (`alias/aws/sns`), que no tiene costo mensual. En dev se verificó que los mails de la Lambda siguen llegando | PR #93 |
| R5 | El add-on de CloudWatch inyectaba instrumentación automática en cada pod nuevo: los pods eran desalojados y la librería de Python fallaba en Alpine | Prueba en dev (ningún analizador lo detectó) | Al forzar la alarma de reinicios, los pods nuevos de carts aparecían como `Evicted` (superaban el límite de almacenamiento) y con un `ImportError` de OpenTelemetry. La causa: el add-on trae activada por defecto la función *Application Signals*, que le agrega 4 contenedores de inicio a cada pod nuevo. Se buscó la opción en el esquema de configuración del add-on, se probó en vivo (`monitorAllServices = false`), se pasó a Terraform y se verificó con un despliegue completo: los 8 pods quedaron sin contenedores inyectados | PR #94 |

### Excepciones justificadas

| # | Hallazgo | Herramienta | Justificación | Mitigación |
|---|---|---|---|---|
| E1 | Nodos de EKS con IP pública (Blocker) y subnets que asignan IP pública | SonarQube, Semgrep | Los nodos necesitan salir a internet para bajar imágenes de ECR y hablar con el API de EKS. Sin IP pública, eso requiere un NAT Gateway (unos USD 32 por mes más el tráfico), que no usamos en AWS Academy por costo. Sin IP pública, los nodos no arrancan | Tener IP pública no es estar abierto: lo que decide quién entra son los security groups, y ninguno abre puertos de los nodos a internet (el único `0.0.0.0/0` es la ruta de **salida**). La tienda se publica solo a través del ALB. IMDSv2 obligatorio en los nodos. En un entorno real: subnets privadas con NAT Gateway |
| E2 | Endpoint público del API de EKS | Semgrep | El pipeline despliega desde los runners de GitHub, que están en internet y cambian de IP. Un endpoint privado exigiría runners propios dentro de la VPC | Todo acceso al API exige credenciales IAM válidas y permisos de Kubernetes. Los logs de auditoría del API están activados (`api` y `audit`) |
| E3 | Tema SNS `alarmas` sin KMS | SonarQube | Este tema lo publica CloudWatch, y CloudWatch no puede publicar en un tema cifrado con `alias/aws/sns`, porque la política de esa clave no se puede modificar para darle permiso. Una clave propia requiere administrar su política, y AWS Academy no lo permite. Si lo cifráramos, las alarmas dejarían de avisar | El mensaje solo trae el nombre y el estado de la alarma, sin datos de usuarios ni de la aplicación. El tema `avisos`, que sí lleva líneas de los logs, está cifrado (R4) |
| E4 | Log groups y variables de entorno de la Lambda sin clave KMS propia | Semgrep | La regla pide una clave propia para controlar quién puede descifrar. AWS ya cifra siempre en reposo los logs y las variables de entorno con sus propias claves. Una clave propia tiene costo y requiere administrar su política (no disponible en AWS Academy) | No contienen secretos: las variables de la Lambda son nombres de recursos y la URL del dashboard. Los logs se borran a los 7 días |
| E5 | El agente de CloudWatch (`cwagent-prometheus`) corre como root | Semgrep | Es la imagen oficial de AWS, que corre como root porque escribe su configuración al arrancar. Correrlo sin root obliga a construir y mantener una imagen propia | `allowPrivilegeEscalation: false` y `drop: ALL` (aunque sea root, no tiene privilegios especiales del sistema). Su cuenta de servicio solo puede leer la lista de pods, y corre en un namespace separado |
| E6 | `secrets: inherit` en los 3 despliegues | Semgrep | `inherit` le pasa todos los secrets al workflow que se llama; el riesgo es que ese workflow no sea confiable. Era necesario: con el pasaje explícito, los secrets del GitHub Environment de cada ambiente llegaban vacíos (se comprobó con la contraseña de la base) | `deploy.yml` es del mismo repositorio, todo cambio pasa por PR con revisión, y sus acciones están fijadas por SHA |
| E7 | Falta `integrity` (SRI) en el ícono de admin y ui | Semgrep | **Falso positivo.** SRI sirve para verificar que un archivo descargado de otro sitio no fue alterado. El ícono no se descarga de ningún lado: es un `data:` URI escrito dentro del propio HTML | No aplica |

Las excepciones están documentadas en el código (comentario junto a cada `nosemgrep`), aceptadas en SonarQube o descartadas en Code scanning con el mismo texto, para que se puedan auditar.

### Pendientes, en orden de prioridad

Esta tabla incluye **todos** los hallazgos abiertos: las 19 alertas de Trivy (Security → Code scanning) y los 47 issues de SonarQube (pestaña Issues de `main`), agrupados en 9 grupos.

Primero va lo que se puede atacar desde afuera y es fácil de arreglar. Al final, lo que no afecta la seguridad.

| Prioridad | Qué es | Dónde se ve | Por qué esa prioridad | Cómo se corrige |
|---|---|---|---|---|
| **1** | Una librería (`qs`) que usa el servidor web de checkout para leer los datos que llegan en cada pedido. Tiene 5 fallas que permiten colgar el servicio con un pedido armado a propósito | Code scanning **#12, #13, #14, #15, #16** | Verificamos que la trae el servidor web de checkout, que está en la imagen y atiende los pedidos que llegan de internet: cualquiera puede intentar atacarla. Y la versión que la corrige es compatible con la actual, así que arreglarla es simple | Actualizar la librería a la versión que indica la alerta |
| **2** | Al construir las imágenes, las librerías se instalan sin fijar la versión exacta y pueden ejecutar sus propios programas durante la instalación (10 issues) | SonarQube: los Dockerfiles de los servicios y los `package.json` de admin y ui | Si alguien publicara una versión maliciosa de una librería, entraría sola en nuestra próxima imagen. Además, construir dos veces lo mismo puede dar resultados distintos: justo lo que observó el auditor ("no se puede repetir un despliegue de la misma manera") | Guardar la lista exacta de versiones (lockfile) en cada servicio, instalar siempre desde esa lista y no permitir que las librerías ejecuten programas al instalarse |
| **3** | Librerías de catalog y orders con fallas de gravedad media o baja. La alerta marca a una de ellas como abandonada por sus autores | Code scanning **#1 a #7, #18, #19** | Las alertas les asignan gravedad media o baja, y la versión que las corrige es compatible con la actual | Actualizar cada librería a la versión que indica su alerta, y reemplazar la que está abandonada |
| **4** | admin y ui responden a cada pedido diciendo con qué tecnología están hechos (2 issues) | SonarQube: `src/admin/src/app.ts` y `src/ui/src/app.ts` | No es una falla en sí, pero le da pistas a un atacante sobre qué fallas buscar. Arreglarlo es una línea de código | Configurar el servidor para que no envíe esa información |
| **5** | ui se conecta con catalog, carts, checkout y orders sin cifrar (`http`) (4 issues) | SonarQube: `src/ui/src/app.ts` | Verificamos que son las direcciones de los otros servicios dentro del clúster (las mismas que define `k8s/07-ui.yaml`): ese tráfico no pasa por internet. Solo sería un riesgo si alguien ya hubiera entrado al clúster | Cifrar las conexiones internas. Requiere certificados para cada servicio: es un cambio grande |
| **6** | Librerías que buscan archivos (`glob` y `minimatch`), con fallas que permiten colgarlas. Las trae `rimraf`, un programa que borra carpetas | Code scanning **#8, #9, #10, #11** | Verificamos que checkout usa `rimraf` solo al compilar (para borrar la carpeta del build anterior), nunca al atender clientes. Pero quedó dentro de la imagen final porque está declarada como dependencia de producción: ocupa lugar y suma riesgo sin ninguna necesidad | Declarar `rimraf` como dependencia de desarrollo. Así no entra en la imagen y desaparecen las 4 alertas, sin actualizar nada |
| **7** | La librería que genera identificadores únicos (`uuid`) en checkout. La alerta le asigna el puntaje más alto de los pendientes | Code scanning **#17** | La descripción de la alerta dice que la falla está solo en algunas funciones de la librería (v3, v5 y v6). Verificamos que checkout usa otra (v4), y solo en un servicio de prueba (`MockOrdersService`): en nuestro uso, la falla no se puede aprovechar | Actualizarla cuando se actualicen las dependencias. La alerta se contradice sobre la versión que la corrige (dice 11.1.1 y también 14.0.0): conviene usar la más reciente |
| **8** | Campos de los formularios de admin y ui sin su etiqueta (24 issues) | SonarQube: issues de fiabilidad en los HTML de admin y ui | No es un problema de seguridad, pero una persona que usa lector de pantalla no puede saber qué escribir en cada campo | Asociar cada campo con su etiqueta |
| **9** | Detalles de programación en el código de los servicios, por ejemplo que checkout arranca sin controlar si el arranque falla (7 issues) | SonarQube: issues de fiabilidad y mantenibilidad en catalog, checkout, admin y ui | Pueden causar errores difíciles de encontrar, pero no son de seguridad | Que el equipo de desarrollo los corrija siguiendo la sugerencia de cada issue |


## 5. Relación con las observaciones del auditor

| Observación del auditor | Qué muestran los análisis |
|---|---|
| 1. Contraseñas y credenciales escritas en archivos del repositorio | Gitleaks revisa todo el historial en cada ejecución y no encuentra secretos. Las contraseñas viven en GitHub Environments y llegan a los pods como Secret de Kubernetes (ADR 0004) |
| 2. Imágenes en un solo paso, sobre imágenes completas y corriendo como root | Trivy image no encuentra vulnerabilidades HIGH ni CRITICAL en las 6 imágenes. Los Dockerfiles son multi-stage, sobre Alpine, y corren con un usuario sin privilegios. La única excepción es el agente de CloudWatch (E5). |
| 3. Base de datos y Redis publicados en puertos de la máquina | Se resolvió con la forma en que desplegamos el sistema: en Kubernetes, la base y Redis solo son accesibles desde adentro del clúster. Desde internet solo se puede entrar a la tienda y al panel de administración, a través del ALB |
| 4. No hay pruebas automatizadas, ni análisis de código ni de dependencias | Hoy el pipeline corre siete controles y bloquea la promoción si alguno falla |
| 5. No se sabe qué versión corre ni se puede repetir un despliegue | Cada imagen se etiqueta con el commit del que sale. Pendiente: fijar las versiones de las dependencias (prioridad 2) y de las herramientas de análisis (recomendación 1 de DevOps) |
| 6. Algunos servicios exponen métricas, pero nadie las recolecta ni las mira | Se resolvió con la observabilidad: un agente lee cada minuto las métricas de catalog, carts y orders y las manda a CloudWatch, donde se ven en el dashboard.|


## 6. Recomendaciones

**Para el equipo de desarrollo de Tero:**

1. **Actualizar las librerías con vulnerabilidades**, empezando por `qs` en checkout. Cada alerta de Code scanning indica la versión que ya corrige el problema.
2. **Fijar las versiones de las dependencias** (lockfiles) en todos los servicios, para que cada build instale exactamente lo mismo.
3. **Escribir tests unitarios** en los microservicios, para que los errores se detecten antes de desplegar y suba la cobertura.
4. **Corregir la accesibilidad de los formularios** que marca SonarQube.

**Para el proceso de DevOps:**

1. **Fijar la versión de las herramientas de análisis.** El pipeline usa `aquasec/trivy:latest`, `zricethezav/gitleaks:latest` y `semgrep/semgrep` sin versión, así que cada ejecución puede correr una versión distinta de la herramienta: el mismo código puede dar otro resultado sin que nadie haya cambiado nada, y si alguien alterara esa imagen, entraría directo al pipeline. *Solución:* usar una versión concreta y actualizarla a propósito, con un PR que pase por los mismos controles.
2. **Escaneo programado de `main`.** Trivy solo corre cuando alguien abre un PR o mergea. Pero las vulnerabilidades nuevas se publican todos los días: la CVE de R2 apareció entre un día y otro, sin cambios en el código, y frenó un PR que no tenía nada que ver con esa dependencia. *Solución:* un workflow con `on: schedule` que corra Trivy sobre `main` todos los días y suba el SARIF a Code scanning. Así la alerta aparece apenas se publica la CVE, y se corrige con su propio PR.
3. **Bloquear también las vulnerabilidades MEDIUM con parche y unificar el criterio de severidad.** El gate bloquea solo HIGH y CRITICAL según la severidad de Trivy, pero Code scanning ordena por el puntaje CVSS, y por eso `uuid` aparece como High sin haber bloqueado el pipeline. *Solución:* una vez corregidas las vulnerabilidades de las dependencias que hoy están abiertas (las 19 alertas de Trivy: pendientes 1, 3, 6 y 7), bloquear también MEDIUM con parche disponible y documentar qué escala de severidad decide.
4. **Decidir qué jobs correr según los archivos cambiados, en lugar de decidir si corre todo el workflow.** El CI tiene un filtro de carpetas a nivel de workflow. Un PR que solo cambiaba Terraform no disparaba el CI, los checks obligatorios nunca se reportaban y GitHub no dejaba mergear (PR #94). Se resolvió agregando `infra/**` al filtro, pero ahora un cambio de infraestructura reconstruye las 6 imágenes y despliega. *Solución:* que el CI corra siempre y que un primer job detecte qué carpetas cambiaron (por ejemplo con `dorny/paths-filter`). Los jobs que no corresponden quedan salteados, y GitHub los cuenta como aprobados.
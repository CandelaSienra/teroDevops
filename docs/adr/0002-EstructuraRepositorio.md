# ADR 0002: Estructura del repositorio

## Contexto

Actualmente el repositorio Tero contiene solo el código de los 6 microservicios, el docker-compose.yml y el script de la base de datos. Para el obligatorio hay que agregar varios componentes nuevos: infraestructura como código (Terraform), pipelines de CI/CD, manifiestos de Kubernetes, pruebas automatizadas y serverless.

El equipo está integrado por una sola estudiante. Además, se trabaja con AWS Academy, donde las credenciales cambian en cada sesión del laboratorio y hay que actualizarlas en los secretos del repositorio cada vez.

## Decisión

Se va a utilizar un único repositorio (monorepo), con una carpeta separada para cada componente:

- .github/workflows: pipelines de CI/CD
- docs/adr: decisiones de arquitectura
- infra: infraestructura como código (Terraform)
- k8s: manifiestos de Kubernetes
- lambda: función serverless
- tests: pruebas funcionales
- src: código de los microservicios (ya existente)

Las carpetas se van a crear a medida que se agrega el contenido de cada componente.

## Alternativas consideradas

Varios repositorios: un repositorio para la aplicación, otro para la infraestructura y otro para los manifiestos de despliegue. Esto permitiría que distintos equipos trabajen de forma independiente y con permisos separados. Esto no es necesario para una sola persona, dado que agrega varias tareas extras, como mantener varios tableros, varios flujos de PR y actualizar las credenciales de AWS Academy en cada repositorio en cada sesión.

## Consecuencias

Todo el proyecto se va a desarrollar en un solo lugar, con un solo tablero Kanban, un solo flujo de PRs y los secretos configurados una sola vez. La separación por carpetas mantiene cada componente ordenado y también simplifica la entrega final en un único archivo.

Si el proyecto y el equipo crecieran, el repositorio se volvería más pesado y sería más difícil separar permisos entre equipos. En ese caso convendría reevaluar la decisión y separar los componentes en repositorios distintos.

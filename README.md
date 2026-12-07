# Tero

Tero es una tienda en línea basada en microservicios. Permite explorar un catálogo de productos por categoría, gestionar un carrito de compras, realizar el checkout y consultar órdenes. Incluye un panel de administración para gestionar productos y ver órdenes.

> Los nombres técnicos (servicios `catalog`, `carts`, `orders`, `checkout`, variables `RETAIL_*`, usuario de base de datos `retail_user`) se mantienen tal como los dejó el equipo de desarrollo original.

Además de la aplicación, este repositorio contiene todo lo necesario para operarla en AWS: la infraestructura definida con Terraform, los manifiestos de Kubernetes, los pipelines de GitHub Actions (con sus controles de calidad y seguridad), la observabilidad y la documentación de las decisiones tomadas.

## Cómo funciona el pipeline

| Workflow | Cuándo corre | Qué hace |
|---|---|---|
| **CI** (`ci.yml`) | En cada PR | Gitleaks (secretos), Semgrep (SAST), Trivy fs (dependencias), SonarQube (calidad) y los tests de la Lambda; build de las 6 imágenes y Trivy image sobre cada una. Si algún control falla, el PR no se puede mergear |
| | Al mergear a `main` | Lo mismo, y además publica las imágenes en ECR (etiquetadas con el commit) y las despliega: **dev** → **test** (automático si pasan las pruebas de dev) → **prod** (requiere aprobación manual) |
| **Terraform** (`terraform.yml`) | En cada PR que cambia `infra/` | Formato, validación y plan |
| | Al mergear a `main` | Apply de `infra/shared` (ECR) y del ambiente dev |
| | A mano (Actions → Terraform → Run workflow) | Plan, apply o destroy del ambiente elegido (dev, test o prod) |

Los umbrales de cada control y sus motivos están en los ADR 0005 y 0007. Los resultados de los análisis están en el [informe de calidad y seguridad](docs/informes/informeCalidadSeguridad.md).

## Pre-requisitos

**Para desplegar en AWS:**

- Una cuenta de **AWS Academy** (se usa el rol `LabRole`).
- Un repositorio en **GitHub** con Actions habilitado.
- Un proyecto en **SonarQube Cloud** vinculado al repositorio.
- El **bucket del estado de Terraform**, creado a mano (paso 1 del despliegue). Es lo único que no se crea con Terraform.

**Para trabajar desde una máquina local** (opcional, todo se puede hacer desde los pipelines):

- [Terraform](https://developer.hashicorp.com/terraform/install) 1.10 o superior (se usa 1.17.2)
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) v2, configurada con las credenciales de AWS Academy
- [kubectl](https://kubernetes.io/docs/tasks/tools/), compatible con Kubernetes 1.35
- [Docker](https://docs.docker.com/get-docker/), para correr los escáneres igual que en el pipeline

## Variables y secretos

Ningún valor sensible está en el repositorio: los secretos se guardan en GitHub y llegan a los pods como Secret de Kubernetes (ver ADR 0004).

### Secrets del repositorio (GitHub → Settings → Secrets and variables → Actions → Repository secrets)

| Secret | Para qué se usa |
|---|---|
| `AWS_ACCESS_KEY_ID` | Credencial de AWS Academy |
| `AWS_SECRET_ACCESS_KEY` | Credencial de AWS Academy |
| `AWS_SESSION_TOKEN` | Token de sesión de AWS Academy |
| `SONAR_TOKEN` | Token del proyecto en SonarQube Cloud |
| `ALERT_EMAIL` | Mail que recibe los avisos de las alarmas (es secret porque el repositorio es público) |

Las credenciales de AWS Academy cambian en cada sesión del laboratorio: hay que actualizar los tres secrets de AWS (y `~/.aws/credentials`, si se trabaja localmente).

### Secrets de cada ambiente (GitHub → Settings → Environments → `dev`, `test`, `prod`)

| Secret | Para qué se usa |
|---|---|
| `DB_PASSWORD` | Contraseña de PostgreSQL |
| `ADMIN_PASSWORD` | Contraseña del panel de administración (usuario `admin`) |
| `ADMIN_JWT_SECRET` | Clave con la que el panel firma las sesiones |

Cada ambiente tiene sus propios valores. El ambiente `prod` tiene además un **revisor obligatorio**: ningún despliegue ni cambio de infraestructura llega a producción sin su aprobación.

### Variables de Terraform

Cada ambiente tiene su archivo de valores en `infra/envs/`: `dev.tfvars`, `test.tfvars` y `prod.tfvars`.

| Variable | Descripción | dev | test | prod |
|----------|-------------|-----|------|------|
| `vpc_name` | Nombre de la VPC | `tero-dev-vpc` | `tero-test-vpc` | `tero-prod-vpc` |
| `vpc_cidr_block` | Rango de direcciones de la VPC | `10.0.0.0/16` | `10.1.0.0/16` | `10.2.0.0/16` |
| `public_subnet_cidr_blocks` | Rangos de las subnets públicas | `10.0.1.0/24`, `10.0.2.0/24` | `10.1.1.0/24`, `10.1.2.0/24` | `10.2.1.0/24`, `10.2.2.0/24` |
| `azs` | Zonas de disponibilidad | `us-east-1a`, `us-east-1b` | igual | igual |
| `cluster_name` | Nombre del clúster EKS | `tero-dev-eks` | `tero-test-eks` | `tero-prod-eks` |
| `kubernetes_version` | Versión de Kubernetes | `1.35` | igual | igual |
| `node_group_name` | Nombre del grupo de nodos | `tero-dev-nodes` | `tero-test-nodes` | `tero-prod-nodes` |
| `node_instance_types` | Tipo de instancia de los nodos | `t3.medium` | igual | igual |
| `node_desired_size` / `node_min_size` / `node_max_size` | Cantidad de nodos | 2 / 1 / 3 | 2 / 1 / 3 | 2 / 2 / 3 |
| `aws_region` | Región de AWS | `us-east-1` (valor por defecto) | igual | igual |
| `alert_email` | Mail de los avisos | sale del secret `ALERT_EMAIL` (variable `TF_VAR_alert_email`) | igual | igual |

Los repositorios ECR se definen en `infra/shared/variables.tf` (uno por microservicio).

## Despliegue paso a paso

### 1. Crear el bucket del estado (una sola vez)

Terraform guarda en un archivo (el *estado*) qué recursos creó y cómo están configurados. Ese archivo se guarda en un bucket de S3, que tiene que existir antes de correr Terraform, así que se crea a mano:

```bash
# Crea el bucket. El nombre de un bucket tiene que ser único en todo AWS,
# por eso lleva el ID de la cuenta al final.
aws s3api create-bucket --bucket tero-tfstate-<ID_DE_CUENTA> --region us-east-1

# Activa el versionado: S3 guarda las versiones anteriores del estado,
# así se puede recuperar si una ejecución lo deja mal.
aws s3api put-bucket-versioning --bucket tero-tfstate-<ID_DE_CUENTA> --versioning-configuration Status=Enabled
```

El ID de la cuenta se obtiene con `aws sts get-caller-identity --query Account --output text`. El nombre del bucket se configura en `infra/envs/providers.tf` y en `infra/shared/providers.tf`.

### 2. Configurar GitHub

1. Cargar los **secrets del repositorio** y los **de cada ambiente** (ver "Variables y secretos").
2. Crear los environments `dev`, `test` y `prod`, y en `prod` agregar el revisor obligatorio.
3. En `main`, exigir revisión de los PR y que pasen los checks del CI antes de mergear.

### 3. Crear los repositorios de imágenes (shared)

Los repositorios ECR son compartidos por los tres ambientes (`infra/shared`), y tienen que existir antes de que el pipeline publique imágenes. No hace falta crearlos a mano: el workflow de Terraform los crea al mergear a `main` un cambio en `infra/`.

El workflow manual (Run workflow) no crea los repositorios, solo los ambientes. Si se necesitan sin hacer un merge (por ejemplo, en una cuenta nueva), se pueden crear desde una máquina local:

```bash
cd infra/shared
terraform init -backend-config="key=tero/shared/terraform.tfstate"
terraform apply
```

### 4. Crear la infraestructura de un ambiente

- **dev:** se crea sola al mergear a `main` un cambio en `infra/`. También se puede crear a mano: Actions → **Terraform** → **Run workflow**, con environment `dev` y action `apply`.
- **test y prod:** a mano, con el mismo workflow (`apply`). En `prod`, la ejecución queda esperando la aprobación del revisor.

El apply de un ambiente crea la red, el clúster EKS, el controller del balanceador y la observabilidad (Container Insights, alarmas, dashboard y la Lambda de avisos).

Al terminar, AWS manda un mail de confirmación a la dirección de `ALERT_EMAIL`: hay que hacer clic en **Confirm subscription** para recibir los avisos.

### 5. Desplegar la aplicación (pipeline)

Cada merge a `main` que cambia el código ejecuta el CI: controles, build de las imágenes, publicación en ECR y despliegue en **dev**. Si pasan las pruebas de dev, despliega en **test**.

Para pasar a **prod**, el job `prod` queda esperando aprobación: en la ejecución del CI aparece **Review deployments**, y el revisor del environment `prod` lo aprueba. Sin esa aprobación, nada llega a producción.

Para desplegar sin un cambio nuevo (por ejemplo, después de crear un ambiente), hay que volver a ejecutar el último CI de `main` (Actions → CI → **Re-run jobs**).

### 6. Obtener la dirección de la tienda

```bash
# Configura kubectl para que se conecte al clúster del ambiente
# (guarda las credenciales y la dirección del clúster en ~/.kube/config).
aws eks update-kubeconfig --region us-east-1 --name tero-dev-eks

# Muestra los Ingress de la tienda: la columna ADDRESS es la dirección
# del balanceador (ALB) que creó el controller.
kubectl get ingress -n tero
```

Con esa dirección, la tienda se abre en el navegador en `http://<ADDRESS>` y el panel de administración en `http://<ADDRESS>:8081`. Puede tardar unos minutos en responder la primera vez, mientras el balanceador se activa.

### 7. Saber qué versión está corriendo

Cada imagen se etiqueta con el commit del que se construyó:

```bash
kubectl get deployments -n tero -o wide
```

La columna `IMAGES` muestra, para cada servicio, el commit desplegado (`.../tero/catalog:<commit>`).

### 8. Destruir un ambiente y verificar que no quede nada

Actions → **Terraform** → **Run workflow**, con el ambiente y action `destroy`. El workflow borra primero los Ingress y después corre el destroy.

Los Ingress se borran primero porque el balanceador (ALB), sus target groups y sus security groups (`k8s-*`) no los crea Terraform: los crea el controller del clúster. Si el clúster se destruye antes, esos recursos quedan huérfanos, siguen costando y no dejan borrar la VPC.

Al terminar, verificar que no haya quedado nada:

```bash
aws eks list-clusters
aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped --query "Reservations[].Instances[].InstanceId" --output text
aws elbv2 describe-load-balancers --query "LoadBalancers[].LoadBalancerName" --output text
aws elbv2 describe-target-groups --query "TargetGroups[].TargetGroupName" --output text
aws ec2 describe-security-groups --filters "Name=group-name,Values=k8s-*" --query "SecurityGroups[].[GroupId,GroupName]" --output text
aws logs describe-log-groups --query "logGroups[].logGroupName" --output text
```

Todos tienen que salir vacíos, salvo los log groups. Ahí puede quedar `/aws/eks/<clúster>/cluster`, que EKS crea por fuera de Terraform, y se borra con `aws logs delete-log-group --log-group-name <nombre>`. Los repositorios ECR no se borran: son compartidos entre los ambientes.

### Trabajar desde una máquina local

En `infra/envs`:

```bash
terraform init -reconfigure -backend-config="key=tero/dev/terraform.tfstate"
terraform plan -var-file="dev.tfvars"
terraform apply -var-file="dev.tfvars"
aws eks update-kubeconfig --region us-east-1 --name tero-dev-eks
```

Para otro ambiente, se cambian `dev` por `test` o `prod`. Antes de destruir un ambiente desde la máquina local hay que borrar sus Ingress (`kubectl delete ingress --all -n tero`).

## Observabilidad

- **Métricas y logs:** Container Insights (CPU, memoria, pods, reinicios y logs de todos los servicios) y un agente que lee las métricas de pedidos de catalog, carts y orders.
- **Dashboard:** en CloudWatch → Dashboards. Su nombre es el del clúster seguido de `-tero` (por ejemplo, `tero-dev-eks-tero` en dev). El link directo sale en el output `dashboard_url` de Terraform.
- **Alarmas:** la tienda sin pods y servicios reiniciándose en loop. Cuando saltan, una Lambda manda un mail con los errores recientes de los logs y el link al dashboard. Qué hacer en cada caso: [runbooks](docs/runbooks/).

## Entorno local

### Requisitos previos

- [Docker](https://docs.docker.com/get-docker/) 24+
- [Docker Compose](https://docs.docker.com/compose/install/) v2.20+

### Inicio rápido

```bash
cp .env.example .env
# Completar los valores de .env (ver los comentarios del archivo)
docker compose up --build
```

| Servicio | URL                   |
|----------|-----------------------|
| Tienda   | http://localhost:8080 |
| Admin    | http://localhost:8081 |

Usuario del admin: `admin`. Contraseña: la definida en `ADMIN_PASSWORD` del archivo `.env`. Los valores de `.env` se pueden generar con `openssl rand -hex 16` (contraseñas) y `openssl rand -hex 32` (`ADMIN_JWT_SECRET`), como indica `.env.example`.

Solo la tienda y el panel de administración publican puertos en la máquina; la base de datos y Redis quedan accesibles únicamente entre los contenedores.

### Comandos útiles

```bash
# Detener los servicios
docker compose down

# Detener y eliminar volúmenes (resetear base de datos)
docker compose down -v

# Reconstruir un servicio específico
docker compose up --build <servicio>

# Ver logs de un servicio
docker compose logs -f <servicio>
```

---

## Arquitectura de microservicios

```
          ┌──────────────────────────────────────────────────┐
          │               Usuario / Navegador                │
          └────────────────────────┬─────────────────────────┘
                                   │ HTTP
          ┌────────────────────────▼─────────────────────────┐
          │                   UI  :8080                      │
          │            Node.js 22 / Express                  │
          └───────┬──────────┬──────────┬────────────┬───────┘
                  │          │          │            │  HTTP (proxy)
        ┌─────────▼────┐ ┌───▼─────┐ ┌──▼────────┐ ┌▼──────────┐
        │   Catalog    │ │  Cart   │ │ Checkout  │ │  Orders   │
        │    :8080     │ │  :8080  │ │  :8080    │ │  :8080    │
        │  Go / Gin    │ │ Python  │ │ NestJS/TS │ │ Go / Gin  │
        └──────┬───────┘ └────┬────┘ └─────┬─────┘ └─────┬─────┘
               │              │            ├──── HTTP ───►│
               │              │            ▼              │
               │              │     ┌───────────────┐     │
               │              │     │    Redis 7    │     │
               │              │     └───────────────┘     │
               └──────────────┴───────────────────────────┘
                                          │
        ┌─────────────────────────────────▼──────────────────────┐
        │                      PostgreSQL 16                     │
        │          catalogdb     │    cartdb    │    orders      │
        └────────────────────────────────────────────────────────┘

          ┌──────────────────────────────────────────────────┐
          │                  Admin  :8081                    │
          │            Node.js 22 / Express                  │
          └────────────────────────┬─────────────────────────┘
                                   │ SQL directo
          ┌────────────────────────▼─────────────────────────┐
          │                  PostgreSQL 16                   │
          └──────────────────────────────────────────────────┘
```

### Flujo de comunicación

| Origen     | Destino    | Protocolo | Descripción                              |
|------------|------------|-----------|------------------------------------------|
| UI         | Catalog    | HTTP REST | Listar y consultar productos             |
| UI         | Cart       | HTTP REST | Agregar, quitar y consultar carrito      |
| UI         | Checkout   | HTTP REST | Iniciar y confirmar el proceso de pago   |
| UI         | Orders     | HTTP REST | Consultar historial de órdenes           |
| Checkout   | Orders     | HTTP REST | Crear orden al confirmar checkout        |
| Checkout   | Redis      | TCP       | Persistencia de sesión de checkout       |
| Catalog    | PostgreSQL | TCP       | Base de datos `catalogdb`                |
| Cart       | PostgreSQL | TCP       | Base de datos `cartdb`                   |
| Orders     | PostgreSQL | TCP       | Base de datos `orders`                   |
| Admin      | PostgreSQL | TCP       | Bases `catalogdb` (crea, modifica y borra productos) y `orders` |

---

## Tecnologías por servicio

| Servicio     | Lenguaje    | Framework     | Imagen de construcción | Imagen final       | Persistencia | Puerto externo |
|--------------|-------------|---------------|------------------------|--------------------|--------------|----------------|
| **ui**       | TypeScript  | Express       | `node:22-alpine`       | `node:22-alpine`   | —            | 8080 |
| **catalog**  | Go 1.27     | Gin + GORM    | `golang:1.27`          | `alpine:3.22`      | PostgreSQL   | — |
| **carts**    | Python 3.12 | FastAPI       | `python:3.12-alpine`   | `python:3.12-alpine` | PostgreSQL | — |
| **checkout** | TypeScript  | NestJS        | `node:22-alpine`       | `node:22-alpine`   | Redis        | — |
| **orders**   | Go 1.27     | Gin + GORM    | `golang:1.27`          | `alpine:3.22`      | PostgreSQL   | — |
| **admin**    | TypeScript  | Express       | `node:22-alpine`       | `node:22-alpine`   | PostgreSQL   | 8081 |
| **db**       | —           | PostgreSQL 16 | —                      | `postgres:16`      | —            | — |
| **redis**    | —           | Redis 7       | —                      | `redis:7-alpine`   | —            | — |

El puerto externo es el que se publica en el entorno local (`docker-compose.yml`). En AWS, la tienda se publica en el puerto 80 del balanceador y el panel de administración en el 8081.

Las imágenes de los 6 servicios se construyen en dos etapas (multi-stage): la primera compila e instala las dependencias, y la imagen final solo lleva lo necesario para ejecutar el servicio.

### Dependencias clave

Las librerías de las que depende el funcionamiento de cada servicio. La lista completa está en el archivo de dependencias de cada servicio (`go.mod`, `requirements.txt` o `package.json`).

| Servicio     | Dependencias destacadas |
|--------------|-------------------------|
| **catalog**  | `gin`, `gorm` + driver de PostgreSQL, `go-gin-prometheus`, OpenTelemetry |
| **orders**   | `gin`, `gorm` + driver de PostgreSQL, `go-gin-prometheus` |
| **carts**    | `fastapi`, `uvicorn`, `psycopg2-binary`, `prometheus-fastapi-instrumentator`, `opentelemetry-api` |
| **checkout** | NestJS (`@nestjs/core`, `@nestjs/platform-express`), `ioredis`, `class-validator` |
| **ui**       | `express`, `http-proxy-middleware` |
| **admin**    | `express`, `pg`, `jsonwebtoken`, `cookie-parser` |

---

## Variables de entorno de los servicios

Estos son los valores con los que corre cada servicio en Kubernetes (manifiestos de `k8s/`). Las marcadas como **secreto** no tienen valor en el repositorio: llegan desde el Secret `tero-secrets`, que el pipeline crea con los secrets del ambiente. En el entorno local, los tres secretos se completan en `.env` (ver `.env.example`).

### UI
| Variable                       | Valor                  |
|--------------------------------|------------------------|
| `RETAIL_UI_ENDPOINTS_CATALOG`  | `http://catalog:8080`  |
| `RETAIL_UI_ENDPOINTS_CARTS`    | `http://carts:8080`    |
| `RETAIL_UI_ENDPOINTS_CHECKOUT` | `http://checkout:8080` |
| `RETAIL_UI_ENDPOINTS_ORDERS`   | `http://orders:8080`   |

### Catalog
| Variable                              | Valor                      |
|---------------------------------------|----------------------------|
| `GIN_MODE`                            | `release`                  |
| `RETAIL_CATALOG_PERSISTENCE_PROVIDER` | `postgres`                 |
| `RETAIL_CATALOG_PERSISTENCE_ENDPOINT` | `db:5432`                  |
| `RETAIL_CATALOG_PERSISTENCE_DB_NAME`  | `catalogdb`                |
| `RETAIL_CATALOG_PERSISTENCE_USER`     | `retail_user`              |
| `RETAIL_CATALOG_PERSISTENCE_PASSWORD` | secreto (`DB_PASSWORD`)    |

### Carts
| Variable                    | Valor                   |
|-----------------------------|-------------------------|
| `PORT`                      | `8080`                  |
| `CART_PERSISTENCE_PROVIDER` | `postgres`              |
| `CART_POSTGRES_HOST`        | `db`                    |
| `CART_POSTGRES_PORT`        | `5432`                  |
| `CART_POSTGRES_DB`          | `cartdb`                |
| `CART_POSTGRES_USER`        | `retail_user`           |
| `CART_POSTGRES_PASSWORD`    | secreto (`DB_PASSWORD`) |

### Orders
| Variable                              | Valor                   |
|---------------------------------------|-------------------------|
| `GIN_MODE`                            | `release`               |
| `RETAIL_ORDERS_PERSISTENCE_ENDPOINT`  | `db:5432`               |
| `RETAIL_ORDERS_PERSISTENCE_NAME`      | `orders`                |
| `RETAIL_ORDERS_PERSISTENCE_USERNAME`  | `retail_user`           |
| `RETAIL_ORDERS_PERSISTENCE_PASSWORD`  | secreto (`DB_PASSWORD`) |

### Checkout
| Variable                                | Valor                  |
|-----------------------------------------|------------------------|
| `RETAIL_CHECKOUT_PERSISTENCE_PROVIDER`  | `redis`                |
| `RETAIL_CHECKOUT_PERSISTENCE_REDIS_URL` | `redis://redis:6379`   |
| `RETAIL_CHECKOUT_ENDPOINTS_ORDERS`      | `http://orders:8080`   |

### Admin
| Variable           | Valor                        |
|--------------------|------------------------------|
| `DB_HOST`          | `db`                         |
| `DB_PORT`          | `5432`                       |
| `DB_USER`          | `retail_user`                |
| `DB_PASSWORD`      | secreto (`DB_PASSWORD`)      |
| `ADMIN_USERNAME`   | `admin`                      |
| `ADMIN_PASSWORD`   | secreto (`ADMIN_PASSWORD`)   |
| `ADMIN_JWT_SECRET` | secreto (`ADMIN_JWT_SECRET`) |

---

## Documentación

- [Documentación completa del obligatorio (PDF)](docs/DocumentacionDevops.pdf)
- [Análisis inicial del repositorio](docs/analisisInicial.md)
- [Decisiones de arquitectura (ADR)](docs/adr/)
- [Informe de calidad y seguridad](docs/informes/informeCalidadSeguridad.md)
- [Procedimientos de respuesta a las alarmas (runbooks)](docs/runbooks/)
- [Diagramas](docs/diagramas.md): arquitectura, pipeline CI/CD con las etapas de seguridad y estrategia de Git.

---

## Estructura del repositorio

```
teroDevops/
├── .github/workflows/
│   ├── ci.yml             # Controles, build de las imágenes y promoción dev → test → prod
│   ├── deploy.yml         # Despliegue a un ambiente (lo usa ci.yml)
│   └── terraform.yml      # Validación, plan, apply y destroy de la infraestructura
├── docs/
│   ├── adr/               # Decisiones de arquitectura (ADR)
│   ├── informes/          # Informe de calidad y seguridad
│   ├── runbooks/          # Qué hacer cuando salta cada alarma
│   └── analisisInicial.md # Análisis del repositorio original
├── infra/
│   ├── modules/           # Módulos reutilizables: networking, eks, alb_controller, ecr, observability
│   ├── envs/              # Cada ambiente: red, clúster, controller y observabilidad (dev, test, prod)
│   └── shared/            # Recursos compartidos entre ambientes (ECR)
├── k8s/                   # Manifiestos de Kubernetes de la aplicación y del agente de métricas
├── lambda/alertas/        # Lambda que arma los avisos de las alarmas, y sus tests
├── tests/                 # Pruebas funcionales (colección de Postman, se corren con Newman)
├── src/                   # Código de los 6 microservicios (ver "Tecnologías por servicio")
├── docker-compose.yml     # Entorno local
├── init-db.sql            # Creación inicial de las bases
└── sonar-project.properties
```

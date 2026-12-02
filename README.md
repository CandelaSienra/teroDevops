# Tero

Tero es una tienda en línea basada en microservicios. Permite explorar un catálogo de productos por categoría, gestionar un carrito de compras, realizar el checkout y consultar órdenes. Incluye un panel de administración para gestionar productos y ver órdenes.

> Los nombres técnicos (servicios `catalog`, `carts`, `orders`, `checkout`, variables `RETAIL_*`, usuario de base de datos `retail_user`) se mantienen tal como los dejó el equipo de desarrollo original.

## Infraestructura y DevOps

Además de la aplicación, el repositorio contiene la infraestructura en AWS definida con Terraform, los pipelines de GitHub Actions y la documentación de las decisiones tomadas.

### Pre-requisitos (infraestructura)

- [Terraform](https://developer.hashicorp.com/terraform/install) 1.10 o superior (se usa 1.17.2)
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) v2, configurada con las credenciales de AWS Academy
- [kubectl](https://kubernetes.io/docs/tasks/tools/), compatible con Kubernetes 1.35
- Una cuenta de AWS Academy (se usa el rol LabRole)
- El bucket del estado de Terraform `tero-tfstate-227249271796`, creado a mano con versionado activado (es lo único que no se crea con Terraform)

### Variables de la infraestructura

Cada ambiente tiene su archivo de valores en `infra/envs/`: `dev.tfvars`, `test.tfvars` y `prod.tfvars`.

| Variable | Descripción | dev | test | prod |
|----------|-------------|-----|------|------|
| `vpc_name` | Nombre de la VPC | `tero-dev-vpc` | `tero-test-vpc` | `tero-prod-vpc` |
| `vpc_cidr_block` | Rango de direcciones de la VPC | `10.0.0.0/16` | `10.1.0.0/16` | `10.2.0.0/16` |
| `public_subnet_cidr_blocks` | Rangos de las subnets públicas | `10.0.1.0/24`, `10.0.2.0/24` | `10.1.1.0/24`, `10.1.2.0/24` | `10.2.1.0/24`, `10.2.2.0/24` |
| `azs` | Zonas de disponibilidad | `us-east-1a`, `us-east-1b` | igual | igual |
| `cluster_name` | Nombre del cluster EKS | `tero-dev-eks` | `tero-test-eks` | `tero-prod-eks` |
| `kubernetes_version` | Versión de Kubernetes | `1.35` | igual | igual |
| `node_group_name` | Nombre del grupo de nodos | `tero-dev-nodes` | `tero-test-nodes` | `tero-prod-nodes` |
| `node_instance_types` | Tipo de instancia de los nodos | `t3.medium` | igual | igual |
| `node_desired_size` / `node_min_size` / `node_max_size` | Cantidad de nodos | 1 / 1 / 2 | 1 / 1 / 2 | 2 / 2 / 3 |
| `aws_region` | Región de AWS | `us-east-1` (valor por defecto) | igual | igual |

Los repositorios ECR se definen en `infra/shared/variables.tf` (uno por microservicio).

### Secrets de GitHub

| Secret | Descripción |
|--------|-------------|
| `AWS_ACCESS_KEY_ID` | Credencial de AWS Academy |
| `AWS_SECRET_ACCESS_KEY` | Credencial de AWS Academy |
| `AWS_SESSION_TOKEN` | Token de sesión de AWS Academy |

Las credenciales de AWS Academy cambian en cada sesión del laboratorio: hay que actualizarlas en los secrets y en `~/.aws/credentials`.

### Despliegue de la infraestructura

El pipeline `.github/workflows/terraform.yml` ejecuta Terraform:

- En cada pull request que modifica `infra/`: valida el formato y el código, y muestra el plan.
- Al mergear a `main`: aplica los cambios en `infra/shared` (ECR) y en el ambiente dev.
- A mano (Actions → Terraform → Run workflow): plan, apply o destroy del ambiente elegido.

Para trabajar desde la máquina local, en `infra/envs`:

```bash
terraform init -reconfigure -backend-config="key=tero/dev/terraform.tfstate"
terraform plan -var-file="dev.tfvars"
terraform apply -var-file="dev.tfvars"
aws eks update-kubeconfig --region us-east-1 --name tero-dev-eks
```

Para otro ambiente, se cambian `dev` por `test` o `prod`. Antes de destruir un ambiente hay que borrar sus Ingress, para que no quede un balanceador huérfano (el pipeline lo hace solo).

### Documentación

- [Análisis inicial del repositorio](docs/analisisInicial.md)
- [Decisiones de arquitectura (ADR)](docs/adr/)

## Requisitos previos (entorno local)

- [Docker](https://docs.docker.com/get-docker/) 24+
- [Docker Compose](https://docs.docker.com/compose/install/) v2.20+

## Inicio rápido

```bash
cp .env.example .env
# Completar los valores de .env (ver los comentarios del archivo)
docker compose up --build
```

| Servicio | URL                   |
|----------|-----------------------|
| Tienda   | http://localhost:8080 |
| Admin    | http://localhost:8081 |

Usuario del admin: `admin`. Contraseña: la definida en `ADMIN_PASSWORD` del archivo `.env`.

## Comandos útiles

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
               │              │            │  HTTP        │
               │              │            └─────────────►│
               │              │     ┌───────────────┐     │
               │              │     │    Redis 7    │◄────┤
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
| Admin      | PostgreSQL | TCP       | Acceso directo a todas las bases         |

---

## Tecnologías por servicio

| Servicio     | Lenguaje       | Framework        | Runtime         | Persistencia      | Puerto externo |
|--------------|----------------|------------------|-----------------|-------------------|----------------|
| **ui**       | TypeScript     | Express          | Node.js 22      | —                 | 8080           |
| **catalog**  | Go 1.24        | Gin + GORM       | Alpine Linux    | PostgreSQL        | —              |
| **cart**     | Python 3.12    | FastAPI          | Python slim     | PostgreSQL        | —              |
| **checkout** | TypeScript     | NestJS           | Node.js 22      | Redis             | —              |
| **orders**   | Go 1.24        | Gin + GORM       | Alpine Linux    | PostgreSQL        | —              |
| **admin**    | TypeScript     | Express          | Node.js 22      | PostgreSQL        | 8081           |
| **db**       | —              | PostgreSQL 16    | —               | —                 | —              |
| **redis**    | —              | Redis 7          | Alpine Linux    | —                 | —              |

### Dependencias clave

| Servicio     | Dependencias destacadas                                               |
|--------------|-----------------------------------------------------------------------|
| **catalog**  | `gin-gonic/gin`, `gorm`, `go-gorm/postgres`, OpenTelemetry           |
| **cart**     | `FastAPI`, `Uvicorn`, `Pydantic`, `psycopg2`, Prometheus client       |
| **checkout** | `NestJS`, `ioredis`, `class-validator`, OpenTelemetry                 |
| **orders**   | `gin-gonic/gin`, `gorm`, `go-gorm/postgres`, Prometheus              |
| **ui**       | `express`, `http-proxy-middleware`                                    |
| **admin**    | `express`, `pg`, `jsonwebtoken`, `cookie-parser`                      |

---

## Variables de entorno

### UI
| Variable                        | Descripción                  | Default               |
|---------------------------------|------------------------------|-----------------------|
| `RETAIL_UI_ENDPOINTS_CATALOG`   | URL del servicio catalog     | `http://catalog:8080` |
| `RETAIL_UI_ENDPOINTS_CARTS`     | URL del servicio cart        | `http://carts:8080`   |
| `RETAIL_UI_ENDPOINTS_CHECKOUT`  | URL del servicio checkout    | `http://checkout:8080`|
| `RETAIL_UI_ENDPOINTS_ORDERS`    | URL del servicio orders      | `http://orders:8080`  |

### Catalog / Orders / Cart
| Variable                               | Descripción           | Default          |
|----------------------------------------|-----------------------|------------------|
| `RETAIL_CATALOG_PERSISTENCE_PROVIDER`  | Tipo de persistencia  | `postgres`       |
| `RETAIL_CATALOG_PERSISTENCE_ENDPOINT`  | Host:Puerto de la DB  | `db:5432`        |
| `DB_PASSWORD`                          | Contraseña PostgreSQL |   obligatoria (en `.env`) |

### Checkout
| Variable                                   | Descripción              | Default               |
|--------------------------------------------|--------------------------|------------------------|
| `RETAIL_CHECKOUT_PERSISTENCE_PROVIDER`     | Tipo de persistencia     | `redis`               |
| `RETAIL_CHECKOUT_PERSISTENCE_REDIS_URL`    | URL de Redis             | `redis://redis:6379`  |
| `RETAIL_CHECKOUT_ENDPOINTS_ORDERS`         | URL del servicio orders  | `http://orders:8080`  |

### Admin
| Variable            | Descripción                | Default                   |
|---------------------|----------------------------|---------------------------|
| `ADMIN_USERNAME`    | Usuario administrador      | `admin`                   |
| `ADMIN_PASSWORD`    | Contraseña administrador   | obligatoria (en `.env`)            |
| `ADMIN_JWT_SECRET`  | Secreto para tokens JWT    | obligatoria (en `.env`) |

---

## Estructura del repositorio

```
teroDevops/
├── .github/workflows/   # Pipelines de CI/CD (GitHub Actions)
├── docs/
│   ├── adr/             # Registro de decisiones de arquitectura
│   └── analisisInicial.md
├── infra/
│   ├── modules/         # Módulos reutilizables: networking, eks, alb_controller, ecr
│   ├── envs/            # Red, cluster y controller de cada ambiente (dev, test, prod)
│   └── shared/          # Recursos compartidos entre ambientes (ECR)
├── docker-compose.yml   # Entorno local
├── init-db.sql          # Creación inicial de las bases
└── src/
    ├── catalog/         # Go - Catálogo de productos
    ├── cart/            # Python - Carrito de compras
    ├── checkout/        # TypeScript/NestJS - Proceso de pago
    ├── orders/          # Go - Gestión de órdenes
    ├── ui/              # TypeScript/Express - Frontend
    └── admin/           # TypeScript/Express - Panel de administración
```

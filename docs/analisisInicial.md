# Análisis inicial del repositorio Tero

Se analizó el repositorio recibido y se contrastó con las observaciones preliminares del auditor. Para cada observación se indica si se confirmó. Al final se listan deudas técnicas y de seguridad encontradas que el auditor no mencionó.

## Observaciones del auditor y evidencia encontrada

### 1. Contraseñas y credenciales escritas en archivos del repositorio
**Confirmado.** Están en el archivo docker-compose.yml, en los servicios db, catalog, carts, orders y admin (retailpassword, admin/admin y change-me-in-production). También en el README.md y en el código del admin.

### 2. Imágenes construidas en un solo paso, sobre imágenes completas y ejecutando como root
**Confirmado.** Los 6 Dockerfiles tienen un solo FROM, usan imágenes completas (node:22, golang:1.24, python:3.12) y no tienen ninguna línea USER.

### 3. Base de datos y Redis publicados en puertos de la máquina anfitriona
**Confirmado.** En el docker-compose.yml la base publica 5433:5432 y Redis publica 6379:6379.

### 4. No hay pruebas automatizadas, ni análisis de código ni de dependencias
**Confirmado.** En el repositorio no existe la carpeta .github/workflows, no hay pipelines ni archivos de test.

### 5. No se sabe qué versión se ejecuta ni se puede repetir un despliegue igual
**Confirmado.** En el docker-compose.yml solo db y redis usan image con versión. Los otros 6 servicios usan build, es decir, se construyen localmente en cada máquina y quedan etiquetados como latest. Además, las imágenes base usan etiquetas que pueden cambiar con el tiempo (node:22, golang:1.24, python:3.12), por lo que dos builds del mismo código en fechas distintas pueden producir imágenes diferentes.

### 6. Servicios que exponen métricas sin que nadie las recolecte
**Confirmado.** catalog, orders y carts tienen instaladas librerías de Prometheus y exponen métricas en /metrics, pero en el docker-compose.yml no hay nada que las recolecte, ni dashboards ni alertas.

## Deudas técnicas y de seguridad que el auditor no mencionó

1. **No hay .gitignore ni .dockerignore.** Sin .gitignore, un archivo con contraseñas se puede subir por error. Sin .dockerignore, COPY copia a las imágenes archivos innecesarios o sensibles.

2. **El README dice que la base y Redis no publican puertos, pero el compose sí lo hace.** En la tabla aparecen marcados con "—". Es una incoherencia: se deben dejar de publicar los puertos y corregir el README.

3. **El README dice que las imágenes son Alpine y slim, pero son completas.** Indica Alpine Linux para catalog y orders, y Python slim para cart, pero los Dockerfiles usan golang:1.24 y python:3.12, que son las imágenes completas. Si fueran reducidas, la etiqueta tendría el sufijo -alpine o -slim.

4. **El README dice que checkout usa OpenTelemetry, pero en su código no hay ninguna librería de telemetría.** La tabla de dependencias del README no coincide con lo que hay en src/checkout.

5. **Un único usuario de base de datos tiene permisos sobre todas las bases.** En init-db.sql, retail_user recibe GRANT ALL PRIVILEGES sobre catalogdb, cartdb y orders. Va contra el principio de mínimo privilegio: cualquier servicio podría leer o modificar la base de otro. Se documenta como recomendación, porque requiere crear un usuario por base y cambiar la configuración de cada servicio. Se priorizan los requisitos de la letra.

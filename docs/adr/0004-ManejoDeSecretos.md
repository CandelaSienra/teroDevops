# ADR 0004: Manejo de secretos

## Contexto

El repositorio original tiene contraseñas escritas en el docker-compose.yml, en el README.md y en el código del admin (observación 1 del auditor). La letra pide que ningún secreto esté en el código ni en los archivos de configuración del repositorio, que el estado de Terraform no guarde valores sensibles sin cifrar, y que el pipeline detecte credenciales expuestas.

Los secretos del proyecto son las credenciales de AWS, la contraseña de PostgreSQL, el usuario y la contraseña del admin y el secreto JWT.

## Decisión

- Las credenciales de AWS se guardan en GitHub Secrets. En la máquina de trabajo están en el archivo de credenciales de AWS, fuera del repositorio.
- Las contraseñas de la aplicación se guardan en GitHub Secrets, separadas por ambiente, con valores distintos en dev, test y prod. El pipeline crea con ellas un Secret de Kubernetes en el cluster, y los servicios lo leen como variables de entorno.
- En el entorno local, las contraseñas van en un archivo .env que no se sube al repositorio (está en el .gitignore). En el repositorio queda un .env.example sin valores reales.
- Los secretos nunca pasan por Terraform, por lo que el estado no los contiene. Además, el estado se guarda cifrado en S3.
- El código del admin deja de tener contraseñas por defecto: si falta una variable, el servicio no arranca.
- El pipeline incluye Gitleaks, que hace fallar el build si detecta credenciales en el código.

## Alternativas consideradas

AWS Secrets Manager: guarda los secretos cifrados en AWS y permite rotarlos. Es la opción adecuada para producción real, pero requiere instalar componentes extra en el cluster para que los servicios los lean. Se descartó por tiempo.

Pasar las contraseñas como variables de Terraform: es más simple, pero los valores quedarían guardados en el estado de Terraform.

## Consecuencias

Ningún secreto queda en el repositorio, y cada ambiente tiene sus propias contraseñas. Si una contraseña se sube por error, el pipeline lo detecta.

Los Secrets de Kubernetes se guardan en base64, que no es cifrado: alguien con acceso al cluster podría leerlos. En producción real se usaría AWS Secrets Manager. Cada vez que cambian las credenciales de AWS Academy hay que actualizarlas en GitHub Secrets.

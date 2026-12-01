# ADR 0003: PostgreSQL y Redis dentro del cluster

## Contexto

Tero necesita una base de datos PostgreSQL, con tres bases (catalogdb, cartdb y orders), y un Redis, que usa el servicio checkout. En el entorno local corren como contenedores del docker-compose. Para la nube hay que decidir dónde ejecutarlos.

La consultoría se desarrolla en AWS Academy, que tiene un crédito limitado y sesiones de cuatro horas. Al terminar cada sesión, la infraestructura de los ambientes se destruye y se vuelve a crear en la siguiente, por lo que ningún dato persiste entre sesiones. El proyecto tiene tres ambientes y un plazo corto.

## Decisión

PostgreSQL y Redis se ejecutan como pods dentro del cluster de cada ambiente, igual que en el docker-compose. Se reutiliza el script init-db.sql para crear las tres bases. No se les asigna almacenamiento persistente.

## Alternativas consideradas

Servicios administrados de AWS (RDS para PostgreSQL y ElastiCache para Redis): AWS se encarga de los backups, las actualizaciones y la alta disponibilidad, por lo que es la opción adecuada para la operación real de Tero. No se aplicó porque en este entorno cobra por hora y haría falta uno de cada uno  por ambiente, agrega tiempo de creación en cada sesión, y su principal ventaja, que los datos persistan, no se aprovecha porque la infraestructura se destruye cada día.

## Consecuencias

No se agrega costo, porque usan el nodo que ya existe. Se crean en segundos y las contraseñas nunca pasan por Terraform.

Como no tienen almacenamiento persistente, si el pod se reinicia se pierden los datos. No hay backups ni alta disponibilidad de la base.


En un futuro se podria implementar la segunda opcion considerada, se puede migrar la base de datos a RDS y Redis a ElastiCache 

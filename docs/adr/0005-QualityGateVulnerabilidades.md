# ADR 0005: Quality gate de vulnerabilidades (SCA y escaneo de imágenes)

## Contexto
La letra (punto 5.2) pide un quality gate que bloquee el pipeline ante vulnerabilidades CRITICAL o HIGH "sin parche disponible", y el punto 5.5 pide documentar las remediaciones o las excepciones justificadas. Se usa Trivy en dos lugares del pipeline: Trivy fs, que revisa los archivos de dependencias (`go.mod`, `yarn.lock`, `requirements.txt`), y Trivy image, que revisa cada imagen construida antes de publicarla.

Al correr Trivy, todas las vulnerabilidades CRITICAL y HIGH encontradas tenían parche: se podían corregir actualizando librerías o la versión del lenguaje (por ejemplo, Go 1.24 ya no recibe correcciones).

## Decisión
Se decidió que el pipeline se frene ante cualquier vulnerabilidad CRITICAL o HIGH, tenga o no parche disponible. Las que tienen parche se corrigen actualizando la librería, la imagen base o la versión del lenguaje. Si aparece una que todavía no tiene parche, se registra como excepción justificada en el archivo `.trivyignore`, con el CVE, el motivo y una fecha de revisión, y se aprueba en un PR como cualquier otro cambio.

## Alternativas consideradas
- **Frenar solo ante vulnerabilidades sin parche (lectura literal de la letra):** deja pasar las vulnerabilidades que sí se pueden arreglar actualizando, y frena el pipeline justo por las que nadie puede arreglar todavía.
- **Frenar solo ante vulnerabilidades con parche (opción `--ignore-unfixed` de Trivy):** es una configuración muy usada, pero las vulnerabilidades sin parche ni siquiera aparecen en el reporte, entonces nadie decide nada sobre ellas.

## Consecuencias
- Ninguna vulnerabilidad grave llega a una imagen sin que alguien lo sepa: o se corrige o queda escrita como excepción con su justificación.
- Obliga a mantener las dependencias actualizadas, lo que implica probar cada actualización para que no rompa los servicios.
- Las excepciones del `.trivyignore` hay que revisarlas en la fecha indicada, para quitarlas cuando salga el parche.

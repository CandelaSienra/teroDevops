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

## Actualización 05/12/2026: excepción de cross-spawn cerrada
- **Qué era:** `cross-spawn` 7.0.6 en checkout, con CVE-2026-137199 (CRITICAL) y CVE-2026-137198 (HIGH), ambas con problemas  solo en Windows (los contenedores corren en Linux). El parche (7.1.0) se publicó el 28/11/2026, pero la regla `npmMinimalAgeGate` de Yarn no permite instalar versiones con menos de 7 días hasta el 05/12/2026. Mientras tanto quedó como excepción en `.trivyignore`, con vencimiento el 06/12/2026.
- **Corrección:** `yarn up -R cross-spawn` en `src/checkout`. La librería llega a través de `foreground-child@3.3.1`, que pide `^7.0.6`; la 7.1.0 entra en ese rango, así que no hizo falta forzar la versión. Solo cambió `yarn.lock`.
- **Cierre:** se eliminaron las dos excepciones de `.trivyignore`, que queda sin excepciones vigentes y con el historial en comentarios.
- **Verificación:** Trivy fs sobre todo el repositorio, con la misma configuración que el CI: 0 vulnerabilidades CRITICAL o HIGH en cart, catalog, checkout y orders.

## Actualización 06/12/2026: nueva vulnerabilidad en cross-spawn
- **Qué pasó:** un día después del cierre anterior, Trivy bloqueó el PR #93 por CVE-2026-137197 (HIGH) en `cross-spawn` 7.1.0, una vulnerabilidad publicada después de la corrección.
- **Corrección:** `yarn up -R cross-spawn` en `src/checkout` (quedó en 7.1.2). No hizo falta una excepción, porque ya había parche.
- **Lección:** las vulnerabilidades nuevas aparecen sin que cambie el código. Ver la recomendación de escaneo programado en el informe de calidad y seguridad.

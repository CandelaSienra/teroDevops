# ADR 0007: Umbrales del quality gate de calidad (SonarQube)

## Contexto
La letra (punto 4.3) pide definir umbrales de calidad (cobertura mínima, cantidad máxima de code smells, etc.) que actúen como quality gate. El análisis de calidad se hace con SonarQube Cloud, en el job "Calidad (SonarQube)" del CI, que espera el resultado del gate (`sonar.qualitygate.wait=true`) y falla si no se cumple. Si ese job falla, no se construyen las imágenes y no se promueve nada a ningún ambiente.

El código de Tero llegó sin tests ni análisis. El análisis de `main` del 05/12/2026, antes de las correcciones de esta etapa, mostraba 65 issues abiertos, rating E en seguridad y 0% de cobertura. Además, la mayor parte de ese código es de la aplicación, que mantiene el equipo de desarrollo de Tero.

## Decisión
Se usa el quality gate **Sonar way**, que evalúa solo el **código nuevo** de cada PR (el enfoque que SonarQube llama *Clean as You Code*). Un PR no se puede mergear si su código nuevo:
- tiene algún issue nuevo de seguridad, fiabilidad o mantenibilidad (exige rating A en las tres).
- tiene security hotspots sin revisar (exige el 100% revisado).
- tiene menos de 80% de cobertura de tests.
- tiene más de 3% de líneas duplicadas.

Cuando un issue no se puede corregir por una restricción real (por ejemplo, lo que permite AWS Academy), se marca como *Accepted* en SonarQube, con un comentario que explica el motivo y la mitigación. Así quedaron registrados, por ejemplo, el de la IP pública de los nodos de EKS y el del tema SNS de las alarmas sin cifrado con KMS.


## Alternativas consideradas
- **Un gate sobre todo el código** (por ejemplo, rating A o cobertura mínima en todo el proyecto): con la deuda heredada, el pipeline hubiera quedado bloqueado desde el primer día, sin importar si el cambio era bueno o malo.
- **Umbrales más bajos** (por ejemplo, 50% de cobertura en el código nuevo): hacen más fácil pasar el gate, pero dejan entrar código nuevo sin probar. El código que agregamos durante la consultoría (la Lambda) cumple el 80% con margen: tiene 100%.
- **Un gate propio en lugar de Sonar way:** permite ajustar cada condición, pero cada valor hay que justificarlo y mantenerlo. Sonar way es el gate recomendado y mantenido por SonarSource, y sus condiciones cubren lo que pide la letra.
- **Sin gate, solo informativo:** el análisis se mira, pero nada impide que entre código con problemas.

## Consecuencias
- La calidad del código no empeora: cada cambio tiene que cumplir el gate para entrar.
- La deuda heredada no se corrige sola: sigue visible en los indicadores globales de SonarQube y en el informe de calidad y seguridad (`docs/informes/informeCalidadSeguridad.md`), que la prioriza.
- Las excepciones quedan visibles y auditables en SonarQube (estado *Accepted*, con su comentario), en lugar de esconderse.
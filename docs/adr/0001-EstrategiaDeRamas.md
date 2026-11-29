# ADR 0001: Estrategia de ramificación

## Contexto
El equipo de obligatorio está integrado por una sola estudiante, se debe de tener al menos tres ambientes (dev, test y prod), y las ramas de feature no deben fusionarse a main/develop sin aprobación de al menos un revisor distinto al autor. Además, el auditor comentó que no se sabe qué versión esta corriendo, ni repetir un despliegue de la misma manera.

## Decisión
Se tomó la decisión de utilizar GitHub Flow con promoción de la misma imagen, el pipeline despliega la misma imagen en dev, test y prod, con un quality gate y aprobación manual para prod. Se utilizan las ramas main, feature y PRs.

## Alternativas consideradas
- **Git Flow:** es más complejo tiene muchas ramas, cada una con un rol especifico, por lo tanto hay que hacer varios merges, sirve para equipos grandes pero para un equipo de una sola persona no conviene.
- **Trunk-based:** se maneja todo en la rama principal, las funcionalidades sin terminar se esconden usando feature flags, interruptores en el código que las prenden o apagan. Es algo más complicado de implementar, la suelen utilizar equipos grandes con automatización.

## Consecuencias
- La que más se adapta a los requisitos del obligatorio es GitHub Flow, que una misma imagen pase de un ambiente al siguiente, con aprobación manual. Es más simple de mantener siendo una sola persona en el equipo.
- Algo negativo es que todo sale de la rama main, si se fusiona un cambio con errores, bloquea los nuevos despliegues hasta revertirlo o corregirlo, es por esto que se trata de mitigarlo teniendo la protección de la rama main, checks del pipeline y quality gates entre ambientes que impiden que una imagen con fallas pase de dev.
- Si el equipo creciera y hubiera más personas, convendría re evaluar la elección y considerar las otras opciones.

# Diagramas

## 1. Arquitectura general del sistema

Cada ambiente (dev, test y prod) tiene su propio VPC y su cluster EKS, creados con Terraform. El repositorio ECR es compartido entre los tres ambientes. La tienda y el panel de administración comparten un mismo ALB: la tienda escucha en el puerto 80 y el admin en el 8081.

```mermaid
flowchart LR
  U[Cliente] --> ALB
  AD[Administrador] --> ALB
  GH[GitHub Actions] -- push imagen --> ECR[(ECR<br/>compartido)]
  GH -- deploy --> UI
  subgraph AWS[AWS · un VPC por ambiente: dev, test, prod]
    ALB[ALB compartido<br/>:80 tienda · :8081 admin]
    subgraph EKS[EKS · namespace tero]
      UI[ui]
      ADM[admin]
      SVC[catalog · carts<br/>orders · checkout]
      DB[(db<br/>Postgres)]
      RD[(redis)]
    end
    subgraph OBS[Observabilidad]
      CW[CloudWatch<br/>logs, métricas, dashboard]
      AL[2 alarmas]
      SA[SNS alarmas]
      LB[Lambda alertas]
      SV[SNS avisos]
    end
  end
  ALB --> UI
  ALB --> ADM
  UI --> SVC
  SVC --> DB
  SVC --> RD
  ADM --> DB
  ECR -. imagen por SHA .-> EKS
  EKS -. add-on y cwagent .-> CW
  CW --> AL --> SA --> LB --> SV --> M[Mail]
  S3[(S3<br/>estado Terraform)]
  classDef obs fill:#E1F5EE,stroke:#0F6E56,color:#085041
  class CW,AL,SA,LB,SV,M obs
```

El detalle de cómo se comunican los microservicios entre sí está en el diagrama de arquitectura del [README](../README.md).

## 2. Pipeline CI/CD con las etapas de seguridad

Las etapas de seguridad están marcadas con otro color. Los cuatro primeros jobs corren en paralelo, y el build solo empieza si pasan todos. En un PR, la imagen se construye y se escanea, pero no se publica. La publicación en ECR y los despliegues ocurren solo después del merge a `main`.

```mermaid
flowchart LR
  S1[Gitleaks<br/>secretos]
  S2[Semgrep<br/>SAST]
  S3[Trivy fs<br/>SCA]
  Q[Tests Lambda<br/>+ SonarQube]
  S1 & S2 & S3 & Q --> B[Build imagen<br/>por servicio]
  B --> T[Trivy image]
  S2 -.-> SEC[(GitHub Security<br/>SARIF)]
  S3 -.-> SEC
  subgraph M[Solo después del merge a main]
    direction LR
    P[Publicar en ECR<br/>tag = SHA] --> D[dev<br/>deploy, validate, tests]
    D --> TE[test<br/>deploy, validate, tests]
    TE --> AP{Aprobación<br/>manual}
    AP --> PR[prod<br/>deploy, validate, tests]
  end
  T --> P
  classDef seg fill:#FAECE7,stroke:#993C1D,color:#712B13
  class S1,S2,S3,T seg
```

## 3. Estrategia de Git (GitHub Flow)

La decisión está en la [ADR 0001](adr/0001-EstrategiaDeRamas.md).

### Ramas cortas desde `main`

Ejemplo real con tres PR que se mergearon seguidos:

```mermaid
gitGraph
  commit id: "main"
  branch feature/sonar
  checkout feature/sonar
  commit id: "análisis con SonarQube"
  commit id: "excepción CVE cross-spawn"
  commit id: "analizar infraestructura"
  checkout main
  merge feature/sonar tag: "PR #86"
  branch fix/dependenciasCarts
  checkout fix/dependenciasCarts
  commit id: "fijar dependencias Python"
  checkout main
  merge fix/dependenciasCarts tag: "PR #88"
  branch feature/promocionAmbientes
  checkout feature/promocionAmbientes
  commit id: "promover imagen dev-test-prod"
  commit id: "solo los secrets necesarios"
  checkout main
  merge feature/promocionAmbientes tag: "PR #89"
```

### Recorrido de un cambio hasta prod

```mermaid
flowchart LR
  A[Rama corta<br/>desde main] --> B[Pull request<br/>a main]
  B --> C{Checks del CI y<br/>revisión de Cande115}
  C -- falla --> A
  C -- pasa --> D[Merge<br/>a main]
  D --> E[Imagen publicada<br/>en ECR con el SHA]
  E --> F[dev: deploy,<br/>validación y tests]
  F --> G[test:<br/>misma imagen]
  G --> H{Aprobación<br/>manual}
  H -- aprobado --> I[prod:<br/>misma imagen]
```

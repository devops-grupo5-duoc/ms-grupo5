# MS Pedido

Microservicio de gestión de pedidos desarrollado con Java 21, Spring Boot y Maven. El repositorio automatiza todo el ciclo de vida del software con GitHub Actions: control de versiones con GitFlow, pruebas automatizadas, análisis de calidad y seguridad, construcción de imágenes Docker, despliegue continuo en Kubernetes (Amazon EKS) con Istio, y monitoreo con AWS CloudWatch.

## Integrantes

- Antonella Castillo
- Pedro López
- Eduardo Fernández

## Índice

1. [Estrategia de ramificación](#1-estrategia-de-ramificación)
2. [Convenciones del repositorio](#2-convenciones-del-repositorio)
3. [Pipelines CI/CD](#3-pipelines-cicd)
4. [Contenedores y orquestación](#4-contenedores-y-orquestación)
5. [Seguridad y calidad](#5-seguridad-y-calidad)
6. [Monitoreo, logging y métricas](#6-monitoreo-logging-y-métricas)
7. [Cumplimiento y auditoría](#7-cumplimiento-y-auditoría)
8. [Configuración requerida en GitHub y AWS](#8-configuración-requerida-en-github-y-aws)
9. [Evidencias por indicador](#9-evidencias-por-indicador)
10. [Uso de inteligencia artificial](#10-uso-de-inteligencia-artificial)

---

## 1. Estrategia de ramificación

### Modelos de ramificación considerados

| Modelo | Cómo funciona | Cuándo conviene | Limitaciones |
| --- | --- | --- | --- |
| **Git Flow** | Dos ramas permanentes: `main` (producción) y `develop` (integración). Ramas temporales `feature/*`, `release/*` y `hotfix/*`. | Equipos que entregan versiones planificadas y necesitan separar lo que está en producción de lo que está en desarrollo. | Más ramas y más merges; si las ramas viven mucho tiempo aparecen conflictos. |
| **GitHub Flow** | Una sola rama permanente (`main`). Cada cambio sale en una rama corta, se revisa en un PR y al fusionar se despliega. | Equipos que despliegan varias veces al día con pruebas automáticas muy completas. | No hay una rama de integración: todo lo que entra a `main` va a producción. |
| **Trunk-Based Development** | Todos integran en `main` (el *trunk*) varias veces al día, con ramas de horas o sin ramas. Las funciones incompletas se ocultan con *feature flags*. | Equipos con mucha experiencia, CI muy rápida y alta cobertura de pruebas. | Exige disciplina y *feature flags*; un error llega rápido a todos. |
| **GitLab Flow** | GitHub Flow + ramas de entorno (`staging`, `production`) por donde se "promueve" el código. | Cuando hay varios ambientes y se quiere ver qué versión hay en cada uno. | Más ramas de entorno que mantener sincronizadas. |

### Modelo elegido: Git Flow adaptado

El proyecto usa **Git Flow adaptado** al tamaño del equipo (3 integrantes):

| Rama | Tipo | Propósito | Se crea desde | Se fusiona en |
| --- | --- | --- | --- | --- |
| `main` | Permanente | Versión estable. Cada push ejecuta el **CD** y despliega en producción (EKS). | — | — |
| `develop` | Permanente | Integración del trabajo del equipo. Cada push ejecuta **CI**, seguridad y cumplimiento. | `main` | `main` (por PR) |
| `feature/*` | Temporal | Nueva funcionalidad o mejora (ej. `feature/istio`, `feature/pruebas-aceptacion`). | `develop` | `develop` (por PR) |
| `hotfix/*` | Temporal | Corrección urgente de producción (ej. `hotfix/revertir-pr40`). | `main` | `main` y luego `develop` |
| `fix/*`, `docs/*`, `test/*`, `ci/*`, `chore/*` | Temporal | Correcciones no urgentes, documentación, pruebas, pipelines y mantenimiento. | `develop` | `develop` (por PR) |
| `dependabot/*` | Temporal (automática) | PRs de Dependabot con actualizaciones de dependencias. | `develop` | `develop` (por PR) |

No se usan ramas `release/*` porque el equipo publica directamente desde `develop` a `main` con un PR; ese PR cumple el rol de "release".

Razones de la elección (basadas en cómo trabaja el equipo):

- **`main` siempre desplegable:** como cada push a `main` despliega en EKS, se necesita una rama separada (`develop`) donde integrar y probar sin afectar producción.
- **Trabajo en paralelo:** cada integrante trabaja en su `feature/*` y los conflictos se resuelven en `develop`, no en producción.
- **Correcciones urgentes sin arrastrar trabajo a medias:** `hotfix/*` sale de `main`, así que una corrección no lleva funcionalidades que aún no están listas. Se usó en `hotfix/revertir-pr40`.
- **Controles distintos por rama:** los PR a `main` solo se aceptan desde `develop` o `hotfix/*` (`control-pr-main.yml`) y los PR a `develop` deben venir de ramas con formato `tipo/descripcion` (`control-pr-develop.yml`).

GitHub Flow o Trunk-Based harían que cada merge llegue directo a producción. Eso exige pruebas muy completas y *feature flags*, que este proyecto no tiene, por eso no se eligieron.

```mermaid
gitGraph
  commit id: "inicio"
  branch develop
  checkout develop
  commit id: "base"
  branch feature/istio
  checkout feature/istio
  commit id: "feat(istio): gateway"
  commit id: "feat(istio): mtls"
  checkout develop
  merge feature/istio id: "PR feature → develop"
  checkout main
  merge develop id: "PR develop → main (CD)"
  branch hotfix/correccion
  checkout hotfix/correccion
  commit id: "fix: corrección urgente"
  checkout main
  merge hotfix/correccion id: "PR hotfix → main"
  checkout develop
  merge main id: "sincronizar develop"
```

### Flujo de trabajo colaborativo (comandos Git)

**Nueva funcionalidad (`feature`):**

```bash
git clone https://github.com/devops-grupo5-duoc/ms-grupo5.git
cd ms-grupo5
git switch develop
git pull origin develop                          # partir de la última versión
git switch -c feature/observabilidad-eft         # rama temporal con la descripción del cambio
# ... cambios ...
git add .
git commit -m "feat(observabilidad): publicar métricas del pipeline en CloudWatch"
git push -u origin feature/observabilidad-eft
# En GitHub: Pull Request feature/observabilidad-eft → develop
#   - corren CI, seguridad, cumplimiento y control de PR
#   - un compañero revisa y aprueba (CODEOWNERS)
#   - se fusiona y se borra la rama
```

**Paso a producción (`develop` → `main`):**

```bash
# En GitHub: Pull Request develop → main con descripción de los cambios
# Al fusionar, el push a main ejecuta CD - Main y espera aprobación del environment "production"
```

**Corrección urgente (`hotfix`):**

```bash
git switch main
git pull origin main
git switch -c hotfix/descripcion-del-error
git commit -am "fix(pedidos): corregir validación de estado"
git push -u origin hotfix/descripcion-del-error
# PR hotfix/... → main (se despliega) y luego main → develop para no perder la corrección
```

### Trazabilidad del código

Cada cambio se puede seguir desde que se escribe hasta que corre en producción:

```text
Issue / PR (#N) → commits (Conventional Commits) → ejecución de GitHub Actions (run ID)
  → imagen Docker etiquetada con el SHA del commit (GHCR y Docker Hub)
  → Deployment de Kubernetes anotado con "commit <SHA> - run <ID>" (kubectl rollout history)
  → /api/v1/info en producción responde con el mismo SHA (lo comprueba la prueba de humo)
  → métricas de ese run en CloudWatch
```

---

## 2. Convenciones del repositorio

### Convenciones de commits

Se utiliza una convención basada en **Conventional Commits**:

```text
tipo(alcance): descripción breve
```

Tipos utilizados:

- `feat`: incorpora una funcionalidad.
- `fix`: corrige un error.
- `refactor`: reorganiza código sin cambiar su comportamiento.
- `test`: incorpora o modifica pruebas.
- `docs`: actualiza documentación.
- `chore`: mantenimiento y configuración.
- `ci`: cambios en los pipelines.
- `release`: preparación de versiones.


Se procura escribir asuntos breves, descriptivos, en minúsculas y relacionados con un único cambio. No deben incluirse contraseñas ni secretos en los commits.

Ejemplos:

```text
feat(pedidos): agregar actualización del estado
fix(pedidos): validar identificador inexistente
test(pedidos): agregar pruebas unitarias del servicio
docs: documentar pipelines de la entrega 2
```

Los mensajes de commit se validan automáticamente en cada PR (`cumplimiento.yml` → *Convención de commits*). Cuando el cambio lo necesita, el cuerpo del commit explica el porqué de la decisión y de la configuración.

### Nombres de ramas

```text
tipo/descripcion-corta
```

Ejemplos: `feature/kubernetes-eks`, `feature/pruebas-aceptacion`, `hotfix/revertir-pr40`, `fix/ci-gitleaks-y-validacion-pr`, `docs/actualizar-readme-ep2`. Siempre en minúsculas, con guiones y describiendo el cambio. `control-pr-develop.yml` rechaza los PR a `develop` cuyo origen no tenga este formato.

### Pull Requests y revisión

- Todo cambio entra por **Pull Request**; nadie hace push directo a `main` ni a `develop` (protección de ramas, ver sección 8).
- La plantilla `.github/pull_request_template.md` pide: qué cambia, por qué, cómo se probó y un checklist (rama correcta, commits, pipelines en verde, sin secretos).
- `.github/CODEOWNERS` define quién revisa cada parte; GitHub pide su aprobación antes de fusionar.
- Un PR solo se fusiona con los checks en verde: CI, seguridad (Snyk, SonarCloud), escaneo de secretos (Gitleaks), cumplimiento y control de PR.
- La revisión considera funcionalidad, manejo de errores, pruebas, claridad del código, ausencia de credenciales y compatibilidad con el resto del microservicio.
- Se prefieren PRs pequeños y de un solo tema; las ramas temporales se borran después del merge.

### Enfoque ágil

El trabajo se organiza en iteraciones cortas (una por evaluación). Cada tarea se trabaja en su propia rama y se integra rápido a `develop`, con retroalimentación inmediata de los pipelines y de la revisión de los compañeros. Los fallos de los pipelines generan Issues automáticos (`notify-on-failure.yml`), que funcionan como tareas pendientes del equipo.

---

## 3. Pipelines CI/CD

Los workflows están en `.github/workflows/`:

| Archivo | Se activa con | Qué hace |
| --- | --- | --- |
| `ci-develop.yml` (**CI**) | push a `develop`; PR a `develop` y `main` | Pruebas unitarias **dentro del contenedor** + integración con Docker Compose. |
| `security-pipeline.yml` | push y PR a `develop`/`main`; lo llama el CD | Snyk (dependencias) y SonarCloud (análisis estático + cobertura + Quality Gate). |
| `secret-scan.yml` | push a `develop`; PR a `develop`/`main` | Gitleaks: busca contraseñas o tokens en todo el historial. |
| `cumplimiento.yml` | push a `develop`; PR a `develop`/`main`; semanal; manual | Auditoría de configuración (Trivy), SBOM, licencias y convención de commits. |
| `cd-main.yml` (**CD**) | push a `main`; manual | Seguridad → pruebas en contenedor → aceptación → build + Trivy + publicación → despliegue en EKS → pruebas de humo → métricas a CloudWatch. |
| `observabilidad.yml` | manual; cambios en `observabilidad/` en `main` | Instala Container Insights (CloudWatch) y Prometheus, Grafana y Kiali de Istio en EKS. |
| `control-pr-develop.yml` | PR a `develop` | Valida el nombre de la rama de origen. |
| `control-pr-main.yml` | PR a `main` | Valida que el origen sea `develop` o `hotfix/*` y que el PR tenga descripción. |
| `notify-on-failure.yml` | cuando termina cualquiera de los anteriores | Si falló, crea (o comenta) un Issue de alerta. |
| `dependabot.yml` | semanal | PRs automáticos para actualizar dependencias de Maven, Docker y Actions. |

### CD - Main paso a paso

```mermaid
flowchart LR
  A[push a main] --> S[Seguridad<br/>Snyk + SonarCloud]
  A --> T[Pruebas unitarias<br/>en contenedor + JaCoCo]
  T --> AC[Pruebas de aceptación<br/>Docker Compose]
  S --> P
  AC --> P[Build imagen<br/>+ escaneo Trivy<br/>+ publicar GHCR/Docker Hub]
  P --> D{Aprobación<br/>environment production}
  D --> K[Despliegue en EKS<br/>kubectl apply + rollout]
  K --> H[Pruebas de humo<br/>health + SHA + latencia]
  H --> M[Métricas a CloudWatch<br/>dashboard + alarmas]
  S -. falla .-> X[Se detiene:<br/>no se publica ni despliega]
  P -. vulnerabilidad crítica .-> X
```

1. **Seguridad:** reutiliza `security-pipeline.yml`. Snyk falla con vulnerabilidades altas o críticas; SonarCloud espera el Quality Gate.
2. **Pruebas unitarias en contenedor:** construye la etapa `test` del `Dockerfile` (ejecuta `mvnw test` dentro del contenedor) y extrae los reportes de JUnit y JaCoCo. Calcula pruebas, fallidas y % de cobertura.
3. **Pruebas de aceptación:** levanta la app y MySQL con Docker Compose y prueba la API real: health `UP`, `/api/v1/info` con el SHA del commit, `200` en `/api/v1/pedidos`, `404` en un pedido inexistente y métricas en `/actuator/prometheus`.
4. **Publicar imagen:** solo si 1, 2 y 3 pasaron (`needs`). Construye la imagen, la escanea con **Trivy** y, si no hay vulnerabilidades críticas, la publica en **GHCR** y **Docker Hub** con las etiquetas `<SHA>` y `latest`.
5. **Despliegue en EKS:** usa el *environment* `production`, que exige la aprobación de un revisor. Cambia la imagen del manifiesto por la del SHA, aplica `k8s/ms-pedido.yaml` y `k8s/istio.yaml`, anota el deployment con el commit y espera el `rollout`.
6. **Pruebas de humo:** contra producción comprueba health, que `/api/v1/info` responda el SHA desplegado y mide la latencia.
7. **Métricas:** corre siempre (`if: always()`), aunque algo falle, y publica los resultados en CloudWatch (sección 6).

Si cualquier paso falla, los siguientes no se ejecutan y producción se queda con la versión anterior. El fallo genera un Issue de alerta y queda registrado en las métricas de CloudWatch.

---

## 4. Contenedores y orquestación

### Dockerfile (multi-stage)

| Etapa | Imagen base | Para qué |
| --- | --- | --- |
| `build` | `eclipse-temurin:21-jdk` | Descarga dependencias (capa en caché mientras no cambie `pom.xml`) y compila el JAR. |
| `test` | (la de `build`) | Ejecuta las pruebas unitarias dentro del contenedor. Solo se construye cuando se pide (`--target test`). |
| `test-reports` | `scratch` | Contiene solo los reportes de pruebas y cobertura, para sacarlos del contenedor. |
| `runtime` | `eclipse-temurin:21-jre-alpine` | Imagen final: solo el JRE y el JAR. Usuario sin privilegios con UID numérico `10001`, `HEALTHCHECK` incluido. |

Buenas prácticas aplicadas: imagen final liviana (sin JDK, Maven ni código fuente), usuario no root, `.dockerignore` para no copiar archivos innecesarios ni secretos, caché de capas y en CI/CD (`type=gha`), y etiquetas por SHA para trazabilidad.

Ejecutar las pruebas en contenedor de forma local:

```bash
docker build --target test .
# o extraer los reportes a la carpeta reportes/
docker buildx build --target test-reports --output type=local,dest=reportes .
```

### Kubernetes (Amazon EKS) — `k8s/ms-pedido.yaml`

| Recurso | Configuración |
| --- | --- |
| `Namespace ms-pedido` | Con `istio-injection: enabled`: cada pod de la app recibe el sidecar de Istio. |
| `Deployment mysql` + `Service` | Base de datos con credenciales en el Secret `mysql-secret` y `readinessProbe`. Excluida del sidecar de Istio. |
| `Deployment ms-pedido` | 2 réplicas, **rolling update sin caída** (`maxSurge: 1`, `maxUnavailable: 0`), `startupProbe`, `readinessProbe` y `livenessProbe` sobre Actuator, *requests* y *limits* de CPU/memoria, y contenedor endurecido (no root, disco de solo lectura, sin escalada de privilegios, sin *capabilities*, `seccomp`). |
| `Service ms-pedido` | Balancea el tráfico entre los pods (puerto `http` 80 → 8080). |
| `HorizontalPodAutoscaler` | **Autoscaling** de 2 a 5 pods cuando la CPU pasa el 70 %. Para bajar espera 5 minutos estable. No se usa la memoria porque la JVM la reserva al arrancar y no la libera: con esa métrica el HPA creaba pods innecesarios que no cabían en el nodo. |
| `PodDisruptionBudget` | **Disponibilidad:** siempre queda al menos 1 pod atendiendo durante mantenciones del clúster. |

### Istio — `k8s/istio.yaml`

| Recurso | Para qué |
| --- | --- |
| `Gateway` | Entrada del tráfico externo por el Istio Ingress Gateway. |
| `VirtualService` | Ruteo hacia `ms-pedido` con *timeout* de 10 s y reintentos solo ante fallas de conexión (no duplica pedidos). |
| `DestinationRule` | **Balanceo de carga** `LEAST_REQUEST`, límite de conexiones y *circuit breaker* (saca del balanceo un pod que responde 5 errores 5xx seguidos). |
| `PeerAuthentication` | **mTLS STRICT:** todo el tráfico entre pods va cifrado y autenticado. |
| `AuthorizationPolicy` | Bloquea `/actuator/prometheus` y `/actuator/metrics` desde Internet; solo se consultan dentro del clúster. |

Istio además genera **métricas de red** de cada petición (tráfico, errores, latencia por servicio) que se ven en Prometheus, Grafana y Kiali (sección 6).

### Docker Compose

Se usa para desarrollo local y para las pruebas de integración y aceptación en los pipelines. Levanta MySQL y la app en una red propia, con *healthchecks*, `depends_on: service_healthy`, límites de memoria/CPU y volumen persistente para los datos.

### Ejecución local con Docker Compose

El proyecto define dos servicios en `docker-compose.yml`:

- `mysql`: base de datos MySQL 8.4, con volumen persistente `mysql_data` y comprobación de salud.
- `ms-pedido`: aplicación Spring Boot, con puerto configurable, comprobación de salud, límites de memoria y CPU y dependencia de MySQL saludable.

Ambos servicios comparten la red `ms-pedido-network`. El servicio de la aplicación puede utilizar una imagen construida localmente o una imagen publicada en GHCR mediante la variable `APP_IMAGE`.

#### Requisitos

- Docker Desktop o Docker Engine con Docker Compose.
- Repositorio descargado.
- Variables de entorno configuradas.

#### Archivo `.env`

En PowerShell, desde la raíz del proyecto:

```powershell
Copy-Item .env.example .env
```

Editar `.env` con contraseñas propias. Las variables son:

| Variable | Descripción |
| --- | --- |
| `MYSQL_DATABASE` | Nombre de la base de datos. |
| `MYSQL_USER` | Usuario utilizado por la aplicación. |
| `MYSQL_PASSWORD` | Contraseña de ese usuario. |
| `MYSQL_ROOT_PASSWORD` | Contraseña del usuario administrador de MySQL. |
| `APP_PORT` | Puerto de acceso desde el equipo anfitrión (predeterminado: `8080`). |

`.env` no debe subirse al repositorio y está contemplado en `.gitignore`.

#### Construcción e inicio

```powershell
docker compose up --build -d
```

El comando construye el microservicio con el Dockerfile y levanta los dos servicios en segundo plano.

#### Comprobaciones

```powershell
docker compose ps
docker compose logs ms-pedido
docker compose logs mysql
```

En Postman o mediante una petición HTTP se puede consultar:

```text
http://localhost:8080/actuator/health
http://localhost:8080/api/v1/pedidos
```

Si `APP_PORT=8081`, las rutas locales pasan a utilizar el puerto `8081`; dentro del contenedor Spring Boot sigue atendiendo en `8080`.

#### Persistencia y detención

El volumen `mysql_data` conserva los datos cuando se detienen o recrean los contenedores, mientras el volumen no se elimine.

```powershell
docker compose down
```

Para volver a iniciar:

```powershell
docker compose up -d
```

No utilizar `docker compose down -v` si se requiere conservar la información, ya que elimina los volúmenes asociados.

#### Problemas frecuentes

- **Puerto ocupado:** cambiar `APP_PORT` y recrear el contenedor.
- **Docker detenido:** iniciar Docker Desktop o el servicio Docker.
- **Error de MySQL:** revisar el estado y los registros del contenedor.
- **Cambio de contraseñas:** modificar `.env` no actualiza automáticamente los usuarios ya creados en un volumen de MySQL existente.
- **Credenciales de AWS vencidas:** en AWS Academy el `AWS_SESSION_TOKEN` dura una sesión del laboratorio. Si `deploy` falla con `ExpiredToken`, se actualizan los secretos `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY` y `AWS_SESSION_TOKEN` y se vuelve a ejecutar el workflow.


---

## 5. Seguridad y calidad

| Control | Herramienta | Dónde | Qué bloquea |
| --- | --- | --- | --- |
| Vulnerabilidades en dependencias | **Snyk** | `security-pipeline.yml` | Falla con severidad **alta o crítica** (`--severity-threshold=high`). Excepciones justificadas y con vencimiento en `.snyk`. |
| Análisis estático y cobertura | **SonarCloud** | `security-pipeline.yml` (en cada PR a `main` y `develop`) | Falla si no pasa el **Quality Gate** (`sonar.qualitygate.wait=true`). Recibe la cobertura de JaCoCo. |
| Vulnerabilidades en la imagen | **Trivy** | `cd-main.yml` → `publish-image` | No publica la imagen si tiene vulnerabilidades **críticas** con parche disponible. Excepciones en `.trivyignore`. |
| Secretos en el código | **Gitleaks** | `secret-scan.yml` | Falla si encuentra contraseñas o tokens en el historial. Falsos positivos revisados en `.gitleaksignore`. |
| Dependencias desactualizadas | **Dependabot** | `.github/dependabot.yml` + alertas del repositorio | Abre PRs semanales a `develop` (Maven, imagen Docker y Actions). |
| Configuración insegura | **Trivy config** | `cumplimiento.yml` | Revisa `Dockerfile` y manifiestos de Kubernetes; falla con hallazgos críticos. |
| Variables protegidas | **GitHub Secrets** | todos los workflows | Tokens y credenciales cifrados; nunca están en el código y se enmascaran (`***`) en los logs. |
| Permisos mínimos | `permissions:` en cada workflow | todos los workflows | El `GITHUB_TOKEN` solo tiene los permisos que cada workflow necesita. |
| Tráfico cifrado | **Istio mTLS STRICT** | `k8s/istio.yaml` | Rechaza tráfico sin cifrar entre pods. |

Secretos usados: `SNYK_TOKEN`, `SONAR_TOKEN`, `DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN`, `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` y, opcional, `ALERT_EMAIL`.

### Pruebas automatizadas

| Tipo | Qué prueba | Dónde corre |
| --- | --- | --- |
| Unitarias (JUnit 5 + Mockito) | `PedidoServiceTest`: consultas, creación, actualización parcial, eliminación y casos de error. | Dentro del contenedor (etapa `test`) en CI y CD. |
| Contexto (Spring Boot + H2) | `MsPedidoApplicationTests`: la aplicación arranca con su configuración. | Igual que las unitarias. |
| Integración (Docker Compose) | App + MySQL reales levantados juntos. | `ci-develop.yml`. |
| Aceptación | Contrato de la API: health, versión, 200/404 y métricas. Deben pasar **antes** de publicar y desplegar. | `cd-main.yml` → `acceptance`. |
| Humo (smoke) | Producción responde y corre el SHA correcto. | `cd-main.yml` → `smoke-test`. |

La cobertura se mide con **JaCoCo** y se publica en SonarCloud, en el resumen de cada ejecución de Actions y en CloudWatch.

---

## 6. Monitoreo, logging y métricas

```mermaid
flowchart LR
  APP[ms-pedido<br/>Actuator + Micrometer] -->|/actuator/prometheus| PROM[Prometheus]
  ENVOY[Sidecar Istio] -->|métricas de red| PROM
  PROM --> GRAF[Grafana<br/>dashboards Istio]
  PROM --> KIALI[Kiali<br/>mapa de servicios]
  APP -->|logs JSON stdout| FB[Fluent Bit<br/>Container Insights]
  FB --> CWL[CloudWatch Logs]
  NODES[Nodos y pods EKS] --> CI[Container Insights]
  GHA[GitHub Actions CD] -->|put-metric-data| CWM[CloudWatch Metrics<br/>MsPedido/CICD]
  CI --> DASH[Dashboard<br/>ms-pedido-devops]
  CWM --> DASH
  CWL --> DASH
  CWM --> ALARM[Alarmas → SNS correo]
  GHA -->|si falla| ISSUE[Issue de alerta en GitHub]
```

### En la aplicación

- **Spring Boot Actuator** expone `/actuator/health` (más `/health/liveness` y `/health/readiness` para Kubernetes), `/actuator/info`, `/actuator/metrics` y `/actuator/prometheus`.
- **Micrometer** publica métricas de la JVM, la base de datos y las peticiones HTTP (cantidad, errores y percentiles de tiempo de respuesta), con las etiquetas `application` y `version` (el SHA desplegado).
- En Kubernetes los **logs salen en JSON (formato ECS)** para poder filtrarlos por nivel, logger o mensaje en CloudWatch Logs Insights.

### En el clúster

| Herramienta | Qué muestra | Cómo se instala |
| --- | --- | --- |
| **CloudWatch Container Insights** | CPU, memoria, pods en ejecución y reinicios por pod; recoge los **logs** de todos los contenedores (Fluent Bit) en `/aws/containerinsights/ms-pedido-eks/application`. | `observabilidad.yml` (addon `amazon-cloudwatch-observability` de EKS). |
| **Prometheus (Istio)** | Métricas de Istio (tráfico, errores 5xx, latencia) y de la app. | `observabilidad.yml`. |
| **Grafana (Istio)** | Dashboards de la malla y de cada servicio. | `observabilidad.yml`. |
| **Kiali** | Mapa del tráfico entre servicios en tiempo real, estado de mTLS y errores. | `observabilidad.yml`. |

Para abrirlas: `kubectl port-forward -n istio-system svc/kiali 20001:20001` (o `svc/grafana 3000:3000`, `svc/prometheus 9090:9090`).

### Métricas del proceso CI/CD en CloudWatch

El job `metricas` de `cd-main.yml` publica en el namespace `MsPedido/CICD` en cada ejecución, falle o no:

| Métrica | Para qué sirve (decisión técnica) |
| --- | --- |
| `PipelineDuracionSegundos`, `BuildDuracionSegundos` | Detectar si el pipeline se vuelve lento (tiempo de build). |
| `PruebasTotales`, `PruebasFallidas` | Ver si se rompieron pruebas y si crecen las pruebas con el código. |
| `CoberturaLineas` (%) | Seguir la tendencia de cobertura; si baja, se agregan pruebas antes de seguir. |
| `VulnerabilidadesCriticas`, `VulnerabilidadesAltas` | Riesgo de seguridad de la imagen publicada. |
| `DespliegueExitoso`, `DespliegueFallido` | Tasa de fallos de despliegue (*change failure rate*). |
| `Disponibilidad`, `LatenciaHealthMs`, `LatenciaPedidosMs` | Si producción responde y qué tan rápido después de cada despliegue. |

El mismo job crea o actualiza:

- El **dashboard `ms-pedido-devops`** (definido en `observabilidad/cloudwatch-dashboard.json`). Junta métricas del pipeline, CPU/memoria/pods de Container Insights, una tabla con los últimos errores de los logs y el estado de las alarmas.
- Tres **alarmas**: `ms-pedido-disponibilidad`, `ms-pedido-despliegue-fallido` y `ms-pedido-vulnerabilidades-criticas`. Si existe el secreto `ALERT_EMAIL`, avisan por correo con Amazon SNS.

### Alertas

- **GitHub:** `notify-on-failure.yml` crea un Issue con la etiqueta `alerta-pipeline` cuando falla CI, CD, seguridad, secretos, cumplimiento o los controles de PR. Si vuelve a fallar, comenta en el mismo Issue.
- **AWS:** las alarmas de CloudWatch cambian a estado `ALARM` y notifican por SNS.

---

## 7. Cumplimiento y auditoría

| Control automatizado | Herramienta / archivo | Estándar de referencia |
| --- | --- | --- |
| Componentes con vulnerabilidades conocidas | Snyk, Trivy, Dependabot | OWASP Top 10 2021 — A06 *Vulnerable and Outdated Components* |
| Secretos expuestos | Gitleaks | OWASP Top 10 — A07 *Identification and Authentication Failures*; ISO/IEC 27001 Anexo A 8.24 (uso de criptografía y claves) |
| Calidad y seguridad del código | SonarCloud (Quality Gate) | OWASP Top 10, CWE; ISO/IEC 25010 (mantenibilidad y fiabilidad) |
| Configuración segura de contenedores y Kubernetes | Trivy config (`cumplimiento.yml`), `securityContext` del Deployment | CIS Docker / Kubernetes Benchmarks; guía de *hardening* de Kubernetes NSA/CISA |
| Inventario de software (SBOM) y licencias | Trivy (CycloneDX) | NIST SSDF (SP 800-218) — gestión de componentes de terceros |
| Control de cambios y segregación de funciones | Protección de ramas, CODEOWNERS, revisión obligatoria en PR, aprobación del environment `production` | ISO/IEC 27001 Anexo A 8.32 (gestión de cambios); NIST SSDF |
| Trazabilidad / registro de auditoría | Conventional Commits (validados en `cumplimiento.yml`), PRs, historial de Actions, SHA en imagen y despliegue, `kubectl rollout history` | ISO/IEC 27001 Anexo A 8.15 (registros) |
| Cifrado en tránsito | Istio mTLS STRICT | ISO/IEC 27001 Anexo A 8.24 |

Los resultados de Trivy config se suben a la pestaña **Security → Code scanning** del repositorio. El SBOM queda como artefacto de cada ejecución. La auditoría también corre **una vez por semana** aunque no haya cambios, para detectar vulnerabilidades publicadas después del último commit.

---

## 8. Configuración requerida en GitHub y AWS

Estas políticas se configuran en la interfaz de GitHub (un administrador del repositorio):

**Protección de ramas** (*Settings → Branches → Add branch ruleset*), para `main` y `develop`:

- *Require a pull request before merging*, con **1 aprobación** como mínimo y *Require review from Code Owners*.
- *Dismiss stale approvals when new commits are pushed*.
- *Require status checks to pass*: `Compilar y probar (en contenedor)`, `Integración con Docker Compose`, `Snyk Security Scan`, `SonarCloud Analysis`, `Gitleaks` y `Auditoría de configuración (Dockerfile y Kubernetes)`.
- *Block force pushes* y *Restrict deletions*.

**Aprobación de despliegues** (*Settings → Environments → production*):

- *Required reviewers*: al menos un integrante. El job `deploy` queda en pausa hasta que alguien lo aprueba en Actions.
- *Deployment branches*: solo `main`.

**Secretos** (*Settings → Secrets and variables → Actions*): los listados en la sección 5. En AWS Academy las credenciales de AWS se renuevan en cada sesión del laboratorio.

**Preparación única del clúster EKS** (`ms-pedido-eks`, `us-east-1`):

```bash
aws eks update-kubeconfig --name ms-pedido-eks --region us-east-1
kubectl apply -f k8s/ms-pedido.yaml        # crea el namespace
kubectl create secret generic mysql-secret -n ms-pedido \
  --from-literal=MYSQL_DATABASE=ms_pedido --from-literal=MYSQL_USER=appuser \
  --from-literal=MYSQL_PASSWORD='<clave>' --from-literal=MYSQL_ROOT_PASSWORD='<clave-root>'
kubectl create secret docker-registry ghcr-secret -n ms-pedido \
  --docker-server=ghcr.io --docker-username='<usuario>' --docker-password='<token con read:packages>'
# Después: Actions → "Observabilidad (instalación en EKS)" → Run workflow
```


---

## 9. Evidencias por indicador

| Indicador | Dónde se evidencia |
| --- | --- |
| IE1 — Modelos de ramificación | Sección 1 (comparación Git Flow, GitHub Flow, Trunk-Based y GitLab Flow). |
| IE2 — Repositorio con ramas estructuradas | Ramas `main`, `develop`, `feature/*`, `hotfix/*`, `fix/*`, `docs/*`; tabla de propósito de cada rama; `control-pr-*.yml`. |
| IE3 — Flujo colaborativo con Git | PRs de `feature/*` a `develop` (ej. #74 Istio, #59 pruebas de aceptación), PRs `develop → main`, `hotfix/revertir-pr40`; comandos en la sección 1. |
| IE4 — Flujo DevOps integrado | `ci-develop.yml`, `security-pipeline.yml`, `cd-main.yml`; despliegue en EKS. |
| IE5 — Convenciones y buenas prácticas | Sección 2, plantilla de PR, CODEOWNERS y validación de commits en `cumplimiento.yml`. |
| IE6 — Contenedores | `Dockerfile` multi-stage, imágenes en GHCR y Docker Hub etiquetadas por SHA. |
| IE7 — Pruebas automatizadas | Pruebas unitarias en contenedor, integración, aceptación y humo; reportes JUnit/JaCoCo como artefactos. |
| IE8 — Escalabilidad y seguridad | HPA, PDB, rolling update, Istio (balanceo, circuit breaker, mTLS); Snyk, SonarCloud, Trivy, Gitleaks, Dependabot y Secrets. |
| IE9 — Despliegue automático con trazabilidad | `cd-main.yml` → EKS, imagen por SHA, `change-cause`, verificación del SHA en producción. |
| IE10 — Orquestación | `k8s/ms-pedido.yaml`, `k8s/istio.yaml`, `docker-compose.yml`. |
| IE11 — Monitoreo y logging | Actuator/Micrometer, logs JSON, Container Insights + CloudWatch Logs, Prometheus, Grafana, Kiali, alertas. |
| IE12 — Métricas y dashboards | Dashboard `ms-pedido-devops` en CloudWatch, dashboards de Grafana/Istio, cobertura en SonarCloud y resúmenes de Actions. |
| IE13 — Cumplimiento y auditoría | `cumplimiento.yml`, pruebas de aceptación antes de producción, environment `production` con aprobación, protección de ramas (sección 7). |

---

## 10. Uso de inteligencia artificial

Conforme a las indicaciones de la asignatura ([bibliotecas.duoc.cl/ia](https://bibliotecas.duoc.cl/ia)):

- **ChatGPT (OpenAI):** apoyo para entender errores de Git, GitHub Actions y Docker durante las evaluaciones parciales.
- **Claude (Anthropic):** apoyo en la Evaluación Final Transversal para revisar el repositorio contra la pauta, proponer configuraciones de pipelines, Kubernetes/Istio, CloudWatch y auditoría, y redactar esta documentación técnica. Los commits en los que participó incluyen la línea `Co-Authored-By: Claude`.

Todo el contenido generado con IA fue revisado y probado por el equipo en los pipelines del repositorio. Las **conclusiones y reflexiones individuales** de la carpeta `conclusiones/` fueron escritas por cada integrante **sin** apoyo de IA.

## Conclusiones individuales

Las reflexiones personales están en la carpeta `conclusiones/`. Cada integrante escribe allí, con sus propias palabras, su aprendizaje y su contribución al proyecto.

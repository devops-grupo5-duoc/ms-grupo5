# ---------- Etapa 1: build ----------
# Compila el proyecto con Maven y JDK 21
FROM eclipse-temurin:21-jdk AS build

WORKDIR /app

# Copia primero los archivos de configuración de Maven para aprovechar la caché de capas
COPY mvnw .
COPY .mvn/ .mvn/
COPY pom.xml .
RUN chmod +x mvnw

# Descarga dependencias para que queden en caché si no cambia pom.xml
RUN ./mvnw -B dependency:go-offline

# Copia el código fuente y compila el proyecto (las pruebas corren en la etapa "test")
COPY src/ src/
RUN ./mvnw -B clean package -DskipTests

# ---------- Etapa 2: test ----------
# Ejecuta las pruebas unitarias DENTRO del contenedor.
# Solo se construye cuando se pide explícitamente (docker build --target test / test-reports),
# por eso no hace más lenta la imagen de producción.
FROM build AS test
RUN ./mvnw -B test

# ---------- Etapa 3: reportes ----------
# Imagen vacía que solo contiene los reportes de pruebas y cobertura,
# para poder sacarlos del contenedor con: docker buildx build --target test-reports --output type=local,dest=reportes .
FROM scratch AS test-reports
COPY --from=test /app/target/surefire-reports/ /surefire-reports/
COPY --from=test /app/target/site/jacoco/ /jacoco/

# ---------- Etapa 4: runtime ----------
# Imagen final liviana con JRE 21 Alpine y usuario no root
FROM eclipse-temurin:21-jre-alpine AS runtime

WORKDIR /app

# Usuario no root con UID numérico (Kubernetes necesita el número para validar runAsNonRoot)
RUN addgroup -S -g 10001 appgroup && adduser -S -u 10001 -G appgroup appuser

# Copia solo el JAR generado desde la etapa de build
COPY --from=build --chown=10001:10001 /app/target/*.jar app.jar

USER 10001

# Puerto expuesto (definido en application.yaml: server.port=8080)
EXPOSE 8080

# Docker revisa por sí solo si la app está sana (lo usan docker run y Docker Compose)
HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=5 \
  CMD wget -qO- http://127.0.0.1:8080/actuator/health/liveness || exit 1

# Punto de entrada: ejecuta la aplicación
ENTRYPOINT ["java", "-jar", "app.jar"]

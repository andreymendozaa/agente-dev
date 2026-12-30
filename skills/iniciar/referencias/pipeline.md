# Pipeline de integración continua

Se crea en la fase 2, con la base ejecutable, y crece con el proyecto. Repite en una máquina limpia lo mismo que se ejecuta en local: si un paso solo existe en el pipeline, nadie lo prueba antes de publicar.

## Dónde
- **GitLab** (`.gitlab-ci.yml`) por defecto.
- **GitHub** (`.github/workflows/ci.yml`) si los requisitos o el remoto del proyecto lo usan.
- Uno solo, salvo que la persona publique en los dos.

## Qué lleva
| Paso | Comando | Detiene |
|---|---|---|
| Secretos | `sh scripts/revisar-secretos.sh` | Sí |
| Documentación | `sh scripts/revisar-docs.sh` | Sí |
| Análisis estático | el del stack, en backend y en frontend | Sí |
| Tipos y compilación | los del stack | Sí |
| Pruebas | todas, con la base de datos real del proyecto como servicio | Sí |
| Dependencias | auditoría del gestor, solo gravedad alta | Sí |

Análisis estático habitual: Node `oxlint` o `eslint`; .NET `dotnet format --verify-no-changes`; Java Checkstyle o SpotBugs; Python `ruff check`; PHP `pint --test` o `phpstan`; Go `golangci-lint`. Cero avisos desde el primer commit: agregarlo al final cuesta una tanda entera.

## Reglas
- Sin `allow_failure` ni `continue-on-error`: un paso que no detiene no es un control.
- Imágenes con la misma versión que el `Dockerfile`, nunca `latest`.
- Dependencias desde el archivo de bloqueo (`npm ci`, `--locked-mode`, `--frozen`).
- Las claves de la base del pipeline son de un solo uso y se generan allí. Las reales van en las variables protegidas del servidor, nunca en el archivo.
- Las pruebas usan una base propia. Nunca recrean la de la demostración.
- Se ejecuta en cada rama `feature/`, en `develop`, en `main` y en las etiquetas `v*`.

## Ejemplo para GitLab (Node y PostgreSQL)
Adáptalo al stack aprobado; no copies pasos que no apliquen.
```yaml
stages: [revision, calidad]

revision:
  stage: revision
  image: { name: "alpine/git:v2.49.1", entrypoint: [""] }
  script:
    - sh scripts/revisar-secretos.sh
    - sh scripts/revisar-docs.sh

backend:
  stage: calidad
  image: node:24.24-alpine
  services: [{ name: "postgres:17.12-alpine", alias: db }]
  variables:
    POSTGRES_HOST_AUTH_METHOD: trust   # base vacía que vive lo que dura el paso
    DB_HOST: db
  script:
    - cd backend
    - npm ci
    - npm run lint
    - npm run typecheck
    - npm test
    - npm audit --omit=dev --audit-level=high

frontend:
  stage: calidad
  image: node:24.24-alpine
  script:
    - cd frontend
    - npm ci
    - npm run lint
    - npm run typecheck
    - npm test
    - npm run build
```
En GitHub Actions son los mismos tres trabajos, con `on: [push, pull_request]`, `permissions: { contents: read }` y las acciones fijadas a una versión.

## Comprobarlo sin publicar
1. Ejecuta los dos scripts de revisión y cada comando de los pasos en un contenedor con la misma imagen.
2. Valida la sintaxis: `glab ci lint` o `actionlint`, si están instalados.
3. Mientras no corra en el servidor, se informa como **"configurado, sin ejecutar en el remoto"**. No se dice que pasa.

# Pipeline de integración continua

Se crea en la fase 2, con la base ejecutable, y crece con el proyecto. Repite en una máquina limpia lo mismo que se ejecuta en local: si un paso solo existe en el pipeline, nadie lo prueba antes de publicar.

## Dónde
- **GitLab** (`.gitlab-ci.yml`) por defecto.
- **GitHub** (`.github/workflows/ci.yml`) si los requisitos o el remoto del proyecto lo usan.
- Uno solo, salvo que la persona publique en los dos.

## Qué lleva
| Paso | Comando | Detiene |
|---|---|---|
| Secretos, también en commits anteriores | `sh scripts/revisar-secretos.sh --historial` | Sí |
| Enlaces y una página por regla de negocio | `sh scripts/revisar-docs.sh` | Sí |
| Análisis estático | el del stack, en backend y en frontend | Sí |
| Tipos y compilación | los del stack | Sí |
| Pruebas | todas, con la base de datos real del proyecto como servicio | Sí |
| Dependencias | auditoría del gestor, solo gravedad alta | Sí |
| Arranque completo (en GitHub) | `docker compose up -d --build --wait` y una petición al punto de salud | Sí |

Análisis estático habitual: Node `oxlint` o `eslint`; .NET `dotnet format --verify-no-changes`; Java Checkstyle o SpotBugs; Python `ruff check`; PHP `pint --test` o `phpstan`; Go `golangci-lint`. Cero avisos desde el primer commit: agregarlo al final cuesta una tanda entera.

## Reglas
- Sin `allow_failure` ni `continue-on-error`: un paso que no detiene no es un control.
- **Historial completo:** `GIT_DEPTH: "0"` en GitLab, `fetch-depth: 0` en GitHub. Una copia superficial no deja ver un secreto borrado después, y el control se detiene.
- Imágenes con la misma versión que el `Dockerfile`, nunca `latest`. Las acciones de GitHub se fijan por SHA, con la versión en un comentario; consulta el SHA en el repositorio oficial de la acción, no lo escribas de memoria.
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
  variables: { GIT_DEPTH: "0" }   # el control de secretos necesita todo el historial
  script:
    - sh scripts/revisar-secretos.sh --historial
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
En GitHub Actions son los mismos tres trabajos, con `on: [push, pull_request]`, `permissions: { contents: read }`, y uno más que prueba lo que hará quien clone el proyecto:
```yaml
  arranque:
    runs-on: ubuntu-24.04
    timeout-minutes: 15
    steps:
      - uses: actions/checkout@<SHA>   # vX.Y.Z
      # Crea aquí las claves de un solo uso que pida .env.example.
      - run: docker compose up -d --build --wait --wait-timeout 180
      - run: curl -fsS http://localhost:<puerto>/<salud>
      - if: failure()
        run: docker compose logs --no-color
```
En GitLab este paso necesita Docker dentro de Docker; si no está disponible, dilo en `docs/VERIFICACION.md` en lugar de simularlo.

## Comprobarlo sin publicar
1. Ejecuta los dos scripts de revisión y cada comando de los pasos en un contenedor con la misma imagen.
2. Valida la sintaxis: `glab ci lint` o `actionlint`, si están instalados.
3. Mientras no corra en el servidor, se informa como **"configurado, sin ejecutar en el remoto"**. No se dice que pasa.

## Después de publicar
1. **GitLab exige verificar la identidad de la cuenta** para prestar sus servidores; sin eso, todo pipeline falla al instante. Lo hace la persona, una sola vez y dentro de gitlab.com. Avísalo **antes** de publicar.
2. Pide a la persona que valide `.gitlab-ci.yml` en **Compilación > Editor de pipelines > Validar**.
3. Mira el resultado de **todos** los pipelines publicados (`develop`, `main` y la etiqueta), no solo de uno: una prueba inestable puede pasar en una rama y fallar en otra con el mismo código.
4. Si uno falla, busca la causa en el registro. Repetirlo hasta que pase esconde la falla.

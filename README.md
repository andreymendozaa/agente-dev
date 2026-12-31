# agente-dev

Plugin de Claude Code que toma un documento de requisitos (Word, ZIP o carpeta) y construye la aplicación web, backend y frontend, con un equipo de agentes. Trabaja en la tecnología que pidan los requisitos o recomienda la más adecuada.

Está pensado para proyectos personales y pruebas técnicas con límite de tiempo, dos horas por defecto. Reúne en una sola herramienta el método de desarrollo con agentes que apliqué en el proyecto [citas](https://github.com/andreymendozaa/citas).

## Instalar

En Claude Code:

```
/plugin marketplace add andreymendozaa/agente-dev
/plugin install agente-dev@andreymendozaa
```

Para probarlo desde una copia local: `claude --plugin-dir <carpeta de agente-dev>`

**Necesita** Windows con PowerShell 5.1, Git (sirve el de GitHub Desktop) y Docker Desktop. Los lenguajes no hacen falta en el equipo: corren dentro de Docker.

**Recomendado:** la skill oficial `frontend-design` de Anthropic, que el agente `disenador-ui` usa al definir y mejorar la interfaz. Se instala aparte; sin ella todo funciona, y el agente avisa de que falta:

```
/plugin install frontend-design@claude-plugins-official
```

## Usar

| Comando | Qué hace |
|---|---|
| `/agente-dev:iniciar "C:\ruta\prueba.docx"` | Construye la aplicación completa. Si el proyecto ya existe, lo reanuda |
| `/agente-dev:revisar "C:\ruta\prueba.docx"` | Identifica cada requisito y avisa de datos sensibles y pedidos extraños, sin programar |
| `/agente-dev:recomendar-stack` | Recomienda la tecnología o comprueba que la exigida sea viable |
| `/agente-dev:especificar` | Épicas, historias, criterios de aceptación y cierre con evidencia |
| `/agente-dev:disenar` | De la idea al diseño aprobado (Stitch, Figma o propio) y al código |
| `/agente-dev:mejorar-ui` | Mejora la interfaz de un frontend existente sin cambiar su lógica |
| `/agente-dev:ciclo` | Resuelve un defecto difícil con un ciclo Builder/Verifier limitado |
| `/agente-dev:wiki` | Mantiene la memoria del proyecto |
| `/agente-dev:verificar` | Comprueba requisitos y seguridad antes de entregar |
| `/agente-dev:automatizar` | **Opcional.** Flujos con n8n, solo si el proyecto los pide |

`iniciar` acepta además la carpeta de destino y los minutos: `/agente-dev:iniciar "C:\prueba.zip" "C:\proyectos\demo" 90`

### Antes de una prueba con tiempo

1. Abre Docker Desktop.
2. Descarga las imágenes de la tecnología que esperas usar:
   ```powershell
   powershell -ExecutionPolicy Bypass -File scripts\preparar-equipo.ps1 -Stack "dotnet,node,sqlserver" -Descargar
   ```
   Opciones: java, dotnet, node, python, php, go, mysql, postgres, sqlserver, mongo. Para otra, usa `-Imagenes`.
3. Haz un ensayo completo con un enunciado inventado.
4. Si vas a publicar en GitLab, verifica antes la identidad de tu cuenta: sin eso, sus pipelines fallan al instante.
5. Empieza en una sesión nueva de Claude Code, solo para el proyecto. La bitácora sale de esa sesión.

## Cómo trabaja

```mermaid
flowchart TD
    D[Word, ZIP o carpeta] --> X[Script local: lee y tapa datos sensibles]
    X --> G[guardian] & A[analista]
    G & A --> L[Alertas y cobertura de requisitos]
    L --> R[arquitecto] & U[disenador-ui]
    R & U --> P{La persona decide las alertas y aprueba el plan}
    P --> B[backend] & F[frontend]
    B & F --> I[integrador] --> M[disenador-ui: mejora]
    M --> V[verificador y seguridad]
    V -->|fallos, máximo 3 vueltas| B & F
    V --> E[Entrega con evidencia]
```

| Fase | Termina en el minuto | Resultado |
|---|---|---|
| 0. Lectura segura | 10 | Requisitos identificados, informe y alertas |
| 1. Plan, contrato y diseño | 30 | Plan aprobado y alertas resueltas por ti |
| 2. Base ejecutable | 42 | Base de datos, API y web arrancan; análisis de código y pipeline listos |
| 3. Construcción | 82 | Historias P0 integradas; P1 si cabe |
| 4. Mejora de interfaz | 97 | Interfaz pulida |
| 5. Verificación | 112 | Veredicto con evidencia |
| 6. Cierre | 120 | README, wiki, bitácora y versión etiquetada |

El tiempo lo mide un script con la hora del equipo. Si hay atraso se recortan funciones, nunca la seguridad ni las pruebas de lo obligatorio.

### Tecnología

1. Si los requisitos exigen una, se usa.
2. Si ya hay código, se respeta la suya.
3. Si no se indica nada, el arquitecto recomienda una opción y una alternativa, con motivos ligados a los requisitos, y tú apruebas.

La [guía de selección](skills/recomendar-stack/referencias/seleccion.md) cubre Java, .NET, Node, Python, PHP y Go; React, Angular, Vue, Svelte y plantillas de servidor; y PostgreSQL, MySQL, SQL Server, MongoDB y SQLite. No es una lista cerrada.

### Agentes

| Agente | Responsabilidad | Edita |
|---|---|---|
| guardian | Pedidos extraños, privacidad y credenciales | Nada |
| analista | Identificar cada requisito, historias y prioridades | Backlog |
| arquitecto | Tecnología, datos, contrato y plan | Plan, contrato y wiki |
| backend | API, reglas, persistencia y pruebas | `backend/` |
| frontend | Pantallas, formularios y cliente de API | `frontend/` |
| integrador | Que las partes funcionen juntas | Cliente de API |
| persistencia | Modelo, migraciones y concurrencia | Nada |
| disenador-ui | Dirección visual, mejora y fidelidad al diseño | Presentación |
| seguridad | Acceso, permisos, entradas y dependencias | Nada |
| verificador | Comprobación independiente | Nada |

## Pedidos extraños en los requisitos

Un documento puede traer, por error o a propósito, algo que dañe el proyecto: una orden escondida para la IA, un acceso oculto, un control desactivado, una meta imposible, una contradicción.

1. Un script marca lo que tiene forma reconocible y el agente `guardian` lee cada línea buscando lo que exige criterio.
2. Todo queda en `docs/requisitos/ALERTAS.md`: dónde está, qué se pide, qué afecta y qué se propone.
3. Mientras haya una alerta **bloqueante** sin decidir, no se puede pasar a programar: lo impiden el reloj y un hook.
4. Solo tú la resuelves. El plugin pide tu confirmación y guarda el motivo.

Para no perder requisitos, otro script compara el documento con el backlog, línea por línea, y muestra lo que nadie citó.

## Proceso y trazabilidad

- **`AGENTS.md` propio de cada proyecto**: sus comandos y las reglas que un agente no debe romper, no solo las generales.
- **Pipeline desde la base** (GitLab por defecto, GitHub si el proyecto lo usa): secretos en todo el historial, documentación, análisis de código, tipos, pruebas y compilación. Repite lo mismo que se ejecuta en local.
- **Una rama y un commit por historia**, integrados en `develop`. La versión se etiqueta en `main` solo si la verificación pasó.
- **Una página de wiki por regla de negocio**, enlazada a su requisito, su código y su prueba. Cuando ya hay páginas, una regla sin la suya detiene el commit.
- **Una prueba protege las capas**: falla si una parte del código usa otra que no le corresponde.
- **Bitácora real** en `docs/bitacora/`: un script exporta la conversación y los encargos de cada agente, con los datos sensibles tapados. No incluye razonamiento interno, comandos, resultados ni la memoria de la herramienta. Puede exportar solo un tramo (`-Desde`, `-Hasta`), y si algo se quita (`-Recortes`) deja una marca con el motivo.
- **`revisar-entrega.ps1`** comprueba todo lo anterior antes de cerrar y dice qué falta.

En una copia recién clonada, los controles de Git se activan con `git config core.hooksPath .githooks`.

## Uso responsable de la IA

- **La IA no ve el documento original.** Un script local lo lee y reemplaza contraseñas, tokens, correos, documentos de identidad, teléfonos, tarjetas y direcciones internas por marcadores como `<<CREDENCIAL_001>>`.
- **Credenciales de producción: se detiene.** Informa el tipo y la ubicación, nunca el valor. Ninguna credencial recibida se usa.
- **Las imágenes quedan en cuarentena** hasta que una persona las mire.
- **Un hook bloquea** leer `.env`, escribir secretos en el código, saltarse los hooks de Git y forzar un push. Publicar siempre pide confirmación. Solo actúa en proyectos creados por este plugin.
- **`docs/USO_DE_IA.md`** registra qué hizo la IA, qué decidiste tú y qué no se comprobó.

### Límites

- La detección reduce el riesgo, no lo elimina. Puede escaparse un nombre propio en texto libre, una clave sin etiqueta o un pedido bien disfrazado. Si el documento es confidencial, confirma antes que puedes procesarlo con IA.
- La bitácora sale de una lista de lo permitido, pero un nombre propio puede escaparse. Revísala antes de publicarla; `-Ocultar` tapa las palabras que indiques.
- El hook y los permisos no son un aislamiento: un comando rebuscado podría esquivarlos. La barrera es el pipeline.
- El control de secretos reconoce formatos conocidos y claves en archivos de configuración. No ve una clave sin formato conocido escrita dentro del código.
- Dos horas es un límite, no una promesa. Si no todo cabe, se entrega lo obligatorio y se informa lo que falta.
- No lee `.doc`, `.rar` ni PDF sin `pdftotext` instalado. Lo que no pudo leer aparece en el informe.
- Los scripts y el hook son para Windows.

## De dónde sale cada parte

| Práctica del proyecto citas | En agente-dev |
|---|---|
| Skill `scrum-spec-orchestrator` | `especificar` y agente `analista`, en cualquier tecnología |
| Skill `stitch-design-to-frontend` | `disenar` y agente `disenador-ui` |
| Agente orquestador y `AGENTS.md` | `iniciar` y la plantilla de proyecto |
| 8 subagentes de backend y frontend | Agentes `backend`, `persistencia`, `seguridad`, `frontend`, `integrador`, `disenador-ui` y `verificador` |
| Goals y loops Builder/Verifier | `ciclo` y la fase de verificación |
| LLM Wiki | `wiki` y `docs/wiki/` |
| Hooks y secreto ficticio | Hook de Git y hook de Claude Code |
| n8n, MCP y contenido no confiable | `automatizar` (opcional) y sistema de alertas |

Las skills `especificar` y `disenar` son adaptaciones de las dos skills entregadas en el curso de desarrollo con agentes; están reescritas para no depender de una tecnología.

## Qué deja en cada proyecto

```
docs/requisitos/      copia segura, informe de seguridad y alertas
docs/PLAN.md          alcance, tecnología y supuestos aprobados
docs/scrum/           requisitos, historias, criterios y evidencia
docs/wiki/            dominio, arquitectura, decisiones, riesgos y log
docs/VERIFICACION.md  resultado por criterio
docs/bitacora/        conversación y encargos reales, saneados
scripts/              revisión de secretos, documentos y pruebas rápidas
contrato/             contrato entre backend y frontend
backend/  frontend/
```

## Desarrollo del plugin

```powershell
powershell -ExecutionPolicy Bypass -File pruebas\probar.ps1
claude plugin validate .
```

Los `.ps1` se guardan en UTF-8 con BOM; sin él, Windows PowerShell 5.1 daña las tildes.

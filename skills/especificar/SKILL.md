---
name: especificar
description: Convierte requisitos en épicas, historias de usuario, tareas, criterios de aceptación y Definition of Done enlazados para Obsidian, y valida o cierra historias con evidencia. No programa ni estima tiempos. Usar para planificar, aprobar o cerrar trabajo Scrum en cualquier tecnología.
argument-hint: "[crear | aprobar HU-NNN | validar HU-NNN] [carpeta]"
---
# Especificar con Scrum

Entrada: `$ARGUMENTS`

Escribes solo en `docs/scrum/`. No tocas código, pruebas, configuración, migraciones ni Git. No pides ni inventas horas, puntos, fechas ni capacidad.

## Dos formatos
- **Compacto**: todo en `docs/scrum/BACKLOG.md`. Es el que usa `iniciar`, porque hay límite de tiempo.
- **Completo**: un archivo por épica e historia. Para proyectos largos o cuando pidan documentación Scrum u Obsidian.

```
docs/scrum/
├── README.md                      índice, incrementos sugeridos y decisiones pendientes
├── epicas/EP-001-nombre.md
└── historias-de-usuario/HU-001-nombre.md
```
Usa `${CLAUDE_SKILL_DIR}/plantillas/epica.md` y `historia.md`. Los ID no cambian ni se reutilizan. Nombres en kebab-case sin tildes. Cada historia enlaza a su épica y cada épica a sus historias con `[[...]]`.

## Crear
1. Lee los requisitos saneados, las alertas y el repositorio. Detecta la tecnología real; no la supongas.
2. Separa RF, RNF y reglas de negocio. Lo que falte es un supuesto o una pregunta, no un requisito inventado.
3. Agrupa por capacidad en épicas y divide en historias pequeñas que se puedan construir en orden. Lo técnico va como tarea dentro de una historia.
4. Cada historia: COMO, QUIERO, PARA; alcance y fuera de alcance; reglas; dependencias; esfuerzo (`Bajo`, `Medio`, `Alto`, `Muy alto`, que mide dificultad y no tiempo; `Muy alto` se divide); tareas; criterios `CA-01...` observables; y una DoD **propia de esa historia**.
5. Sugiere incrementos: cada uno entrega algo que se puede probar.
6. Un requisito con alerta pendiente queda `Bloqueada`.

Estados: `Borrador`, `Pendiente de aprobación`, `Aprobada`, `En desarrollo`, `En validación`, `Completada`, `Bloqueada`. Solo la persona aprueba.

## Validar y cerrar
1. Reúne tú la evidencia: código, pruebas y su resultado, contrato, migraciones, historial de Git. Un nombre de archivo no es evidencia.
2. Registra por criterio y por punto de la DoD: `Cumple`, `No cumple` o `No verificable`, con la ruta o el comando. `No verificable` no es `Cumple`.
3. `Completada` solo si todo lo obligatorio cumple. Si no, queda `En validación` y se anota qué falta.
4. No corrijas código para que pase.

Resume solo lo que la persona debe decidir: épicas, historias, incrementos, riesgos y pendientes.

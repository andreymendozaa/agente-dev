---
name: recomendar-stack
description: Recomienda la tecnología más adecuada para una aplicación web (backend, frontend, base de datos y ejecución) o adopta la que piden los requisitos y comprueba que sea viable. Usar cuando pregunten qué tecnología conviene, qué stack usar o si el pedido es compatible.
argument-hint: "[carpeta del proyecto o descripción]"
---
# Recomendar la tecnología

Entrada: `$ARGUMENTS`

1. Reúne lo que decide: requisitos (`docs/requisitos/REQ-*.md` y `docs/scrum/BACKLOG.md` si existen), código actual, tiempo, lo que la persona domina y dónde se ejecutará. Si hay un documento sin procesar, no lo abras: usa antes `/agente-dev:revisar`.
2. Clasifica cada tecnología mencionada: **exigida**, **preferida**, **prohibida** o **solo citada como ejemplo**, con su fuente.
3. Aplica `${CLAUDE_SKILL_DIR}/referencias/seleccion.md`.
4. Confirma en documentación oficial versiones con soporte y compatibilidad entre piezas. No pongas datos del cliente en las búsquedas.

Responde:
- **Recomendación** en una línea.
- Tabla `pieza | elección | motivo ligado a un requisito | exigida o decidida`.
- **Alternativa** y en qué caso la elegirías.
- **Riesgos**: qué no quedaría bien resuelto y qué falta saber.

Si lo exigido no es viable o se contradice, dilo primero y propón la salida menos costosa. No cambies una exigencia por tu cuenta.

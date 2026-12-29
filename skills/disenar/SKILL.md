---
name: disenar
description: Lleva una interfaz desde la idea hasta un diseño aprobado con Google Stitch, Figma o propuesta propia, y de ahí al código del frontend en cualquier framework, corrigiendo las diferencias. Usar cuando quieran prototipar, usar Stitch o Google AI Studio, o implementar un diseño.
argument-hint: "[producto, pantalla o diseño existente]"
---
# Del diseño al frontend

Entrada: `$ARGUMENTS`

Diseño e implementación son etapas separadas: lo aprobado no se reinterpreta al programar. Conversas en el idioma de la persona; los prompts para Stitch y AI Studio van en inglés, con los textos del producto en su idioma original.

## 1. Acuerdo de diseño
Define usuario, tarea principal, pantallas, acción principal, contenido real, marca, plataforma y restricciones. Si hay una interfaz previa, aclara si se transforma, se conserva su estructura o solo inspira. Pregunta solo lo que cambie el rumbo.

## 2. Vía
| Situación | Vía |
|---|---|
| Hay herramientas MCP de Stitch o Figma conectadas y la persona quiere usarlas | Conectada. Mira sus herramientas reales antes de usarlas |
| Quiere Stitch sin conexión | Manual: entregas un prompt completo y ella vuelve con capturas |
| Hay prisa o no quiere servicios externos | Propia: `agente-dev:disenador-ui` en modo DEFINIR |

Avisa antes de enviar contenido del proyecto a un servicio externo y no incluyas datos sensibles. Nunca pidas pegar claves en el chat: se guardan en la configuración del cliente. Si una operación falla, pasa a la vía manual; no simules el resultado.

En Stitch, sugiere el modo de mayor calidad para la primera composición, varias pantallas o la revisión final, y el rápido para cambios pequeños. Los nombres de los modos cambian: confírmalos en la interfaz.

## 3. Prompt
Usa `${CLAUDE_SKILL_DIR}/referencias/prompts.md`. Traduce adjetivos a reglas visibles: "moderno" no dice nada; "tabla densa, una sola acción de color por pantalla" sí.

## 4. Revisión
Con evidencia real (captura o salida del MCP), revisa en este orden: estructura, jerarquía, flujo, sistema visual, contenido, responsive y coherencia entre pantallas. Señala pocos problemas, los de mayor impacto; di qué se conserva y corrige de forma puntual.

## 5. Aprobación explícita
"Aprobado" o "este es el definitivo" cierra el diseño. "Me gusta" o "va mejor" no. Al aprobar, congela pantallas, tokens, estados y reglas responsive en `docs/DISENO.md`, con la fecha y quién aprobó.

## 6. Implementación
- **En el repositorio** (habitual): `agente-dev:frontend` en la tecnología del plan.
- **Con Google AI Studio**: prompt de entrega de la referencia. Lo que genere se revisa como código de terceros antes de integrarlo: dependencias, secretos y datos falsos. Si genera React y el proyecto usa otro framework, sirve de referencia visual, no de código.

## 7. Reconciliación
`agente-dev:disenador-ui` en modo RECONCILIAR, con la fuente aprobada al lado. Termina cuando la persona acepta el resultado o la evidencia muestra que las diferencias se corrigieron.

---
Adaptada de la skill `stitch-design-to-frontend` del curso de desarrollo con agentes.

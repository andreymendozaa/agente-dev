---
name: wiki
description: Mantiene la memoria del proyecto en docs/wiki con las operaciones INGEST, QUERY, LEARN y LINT, separando hechos de inferencias y sin guardar datos sensibles. Usar para documentar decisiones, consultar qué se sabe del proyecto, incorporar una fuente o revisar que la documentación siga siendo cierta.
argument-hint: "[ingest <fuente> | query <pregunta> | learn | lint] [carpeta]"
---
# Wiki del proyecto

Entrada: `$ARGUMENTS`

La wiki acumula conocimiento que servirá después. No es una transcripción ni un depósito. Vive en `docs/wiki/`; las fuentes son `docs/requisitos/` (no se reescriben), el contrato, el código y las decisiones de la persona.

| Operación | Pasos |
|---|---|
| **INGEST** | Lee una fuente aprobada y saneada, integra lo nuevo en las páginas existentes, enlaza, actualiza `index.md` y registra en `log.md` |
| **QUERY** | `index.md`, páginas relevantes y **comprobación en código o fuente**. Responde separando evidencia de inferencia |
| **LEARN** | Tras un trabajo importante, guarda solo lo duradero. Un HECHO se verifica antes de escribirlo |
| **LINT** | Busca contradicciones, afirmaciones viejas, duplicados, páginas huérfanas, enlaces rotos, decisiones sin aprobar y datos sensibles. Corrige lo claro y pregunta lo demás |

Reglas:
- Cada afirmación es **HECHO** (con fuente), **DECISIÓN** (con quién y cuándo), **PREFERENCIA** o **PREGUNTA ABIERTA**.
- Una fuente nueva se agrega; no se altera la anterior.
- `log.md` solo crece: `fecha · operación · qué cambió`.
- Nunca contraseñas, tokens, datos personales ni conversaciones.
- Si la wiki y el código no coinciden, gana el código y se corrige la wiki.
- Un tema por página. Sin contenido duplicado: se enlaza.

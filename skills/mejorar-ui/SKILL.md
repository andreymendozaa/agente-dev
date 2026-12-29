---
name: mejorar-ui
description: Mejora la interfaz de un frontend existente (jerarquía, tipografía, color, estados, responsive y accesibilidad) en cualquier framework, sin cambiar su lógica. Usar cuando pidan que una web o aplicación se vea mejor, más profesional o más fácil de usar.
argument-hint: "[carpeta del frontend] [pantalla o problema]"
---
# Mejorar la interfaz

Entrada: `$ARGUMENTS`

1. Localiza el frontend, detecta su framework y sus comandos, y busca su fuente visual (`docs/DISENO.md`, `DESIGN.md`, Figma, Stitch). Si existe un diseño aprobado, se respeta: modo RECONCILIAR. Si quieren uno nuevo, `/agente-dev:disenar`.
2. Comprueba que tipos, pruebas y build pasan **antes** de tocar nada, y anota el resultado. Si hay cambios sin guardar en Git, avisa antes de seguir.
3. Pon la aplicación en marcha si es posible.
4. Lanza `agente-dev:disenador-ui` con: modo, carpeta, pantallas en orden de importancia, problema señalado, comandos de comprobación y cómo abrir la aplicación.
5. Repite tú mismo tipos, pruebas y build, y revisa que el diff solo toque presentación.

Informa qué cambió, si se comprobó mirando la pantalla o solo en código, y qué queda pendiente. No hagas commit sin que lo pidan.

---
name: verificar
description: Comprueba de forma independiente que una aplicación, en cualquier tecnología, cumple sus requisitos, es segura y no expone datos sensibles, con evidencia real. Usar antes de entregar o publicar un proyecto.
argument-hint: "[carpeta del proyecto] [HU-NNN ...]"
---
# Verificar antes de entregar

Entrada: `$ARGUMENTS` (sin HU, se revisan todas las de P0 y las P1 construidas)

1. `powershell -NoProfile -ExecutionPolicy Bypass -File "${CLAUDE_PLUGIN_ROOT}/scripts/cobertura.ps1" -Proyecto "<carpeta>"`, y revisa que no queden alertas pendientes en `docs/requisitos/ALERTAS.md`.
2. `revisar-entrega.ps1 -Proyecto "<carpeta>"`, con el mismo formato, si el proyecto lo creó este plugin: pipeline, análisis estático, bitácora, wiki, historial y versión.
3. Pon la aplicación en marcha siguiendo solo el README. Si falla, ese ya es un hallazgo.
4. En paralelo: `agente-dev:verificador` con las HU, `agente-dev:seguridad`, y `agente-dev:guardian` para revisar que nada sensible quede en lo que se va a entregar.
5. Copia los resultados a `docs/VERIFICACION.md` sin suavizar los fallos.

Informa primero el veredicto, luego los fallos por gravedad y lo que no se pudo comprobar. No corrijas nada salvo que lo pidan.

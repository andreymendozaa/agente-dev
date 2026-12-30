#!/usr/bin/env sh
# Revisa la documentacion: enlaces relativos rotos y partes de plantilla sin completar.
# No revisa docs/requisitos (texto del cliente) ni docs/bitacora (conversaciones).
set -eu
cd "$(git rev-parse --show-toplevel)"

lista=$(mktemp); enlaces=$(mktemp)
trap 'rm -f "$lista" "$enlaces"' EXIT
git -c core.quotepath=off ls-files '*.md' | grep -Ev '^docs/(requisitos|bitacora)/' > "$lista" || true

fallo=0
while IFS= read -r f; do
  [ -f "$f" ] || continue
  # "COMPLETAR" solo avisa: durante la construccion es normal que falte algo. Lo exige revisar-entrega.
  if grep -q '<!-- COMPLETAR' "$f"; then echo "AVISO, falta completar: $f"; fi
  # Los bloques de codigo no cuentan.
  awk '/^[ \t]*```/{c=!c;next} !c{gsub(/`[^`]*`/,"");print}' "$f" | grep -oE '\]\([^)[:space:]]+' | sed 's/^](//' > "$enlaces" || true
  while IFS= read -r e; do
    case "$e" in http://*|https://*|mailto:*|\#*) continue ;; esac
    ruta=$(printf '%s' "${e%%#*}" | sed 's/%20/ /g')
    if [ ! -e "$(dirname "$f")/$ruta" ]; then echo "ENLACE ROTO en $f: $e"; fallo=1; fi
  done < "$enlaces"
done < "$lista"
exit "$fallo"

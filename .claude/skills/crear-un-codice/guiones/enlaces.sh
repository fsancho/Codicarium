#!/bin/bash
# enlaces.sh <carpeta del códice> "<qué entra>"   (desde la raíz de Codicarium, con portal/web recién generado; S = carpeta de trabajo)
# Rehace los enlaces del mapa a otros códices, y commit, push y publicar. Se salta un códice con cambios sin guardar.
C=$(cygpath -m "$PWD" 2>/dev/null || pwd); cd "../$1" || exit 1
[ -z "$(git status --porcelain)" ] || { echo "== $1 SALTADO: cambios sin guardar"; exit; }
julia --startup-file=no --project=Julia/Servidor herramientas/mapa/otros_codices.jl --desde="$C/portal/web/conceptos.json" > "$S/enl_$1.log" 2>&1
git add Mapa/otros_codices.js Mapa/otros_codices.json
git diff --cached --quiet || { git commit -q -m "Enlaces del mapa a otros códices: entra $2

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>" && git push -q 2>&1 | grep -v warning | tail -1; }
julia --startup-file=no --project=Julia/Servidor herramientas/publicacion/github_pages.jl > "$S/pub_$1.log" 2>&1; e=$?
echo "== $1 $(git log --oneline -1 | cut -c1-60) | salida $e | $(grep -i 'subida\|error\|ya está' "$S/pub_$1.log" | tr '\n' ' ') | $(git status -sb | head -3 | tr '\n' ' ')"

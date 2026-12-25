---
name: propagar-y-publicar
description: Llevar un cambio del sistema Codicarium a todos los códices de la lista (actualizar_sistema.jl --aplicar, commit y push en cada uno) y volver a publicar sus webs en GitHub Pages, comprobando que la web publicada ya sirve el cambio. Úsala cuando el autor pida «súbelo», «propágalo», «publica las webs» o el ciclo habitual tras un cambio del sistema; también para publicar solo la web de un códice tras cambiar su contenido o su libro.toml.
---

# Propagar el sistema y publicar las webs

El ciclo habitual tras cambiar el sistema en este repositorio. Cada paso que sube algo (commit, push, publicar) necesita
que el autor lo haya pedido en esta conversación («súbelo», «propágalo», «publica»): si no, se le pregunta antes.

## Antes de empezar

1. **Probado en el códice de ejemplo** (este repositorio): la página en el navegador (skill `probar-en-navegador`), el
   servidor o el panel, según lo que se haya cambiado. No se propaga nada sin probar. Si el cambio es grande o toca
   herramientas que regeneran algo, la BATERÍA DE PRUEBAS, que trabaja sobre una copia y no toca nada:
   `julia --project=Julia/Servidor pruebas/bateria.jl [<códice>] [--rapida] [--solo=a,b]` (sin códice, el de ejemplo;
   con `../HowACodexIsMade`, el tutorial inglés con el sistema de aquí; `--rapida` se salta los resultados, las
   prácticas y las páginas en Chrome, que son lo lento: unos 5 min en total). Sus avisos pueden ser esperados (un
   registro que el sistema nuevo escribe distinto): mirarlos antes de seguir.
2. **Los códices**: los de la lista de `CLAUDE.md` (hoy IA, Lógica, FYPI, NetLogo, Inferencia Causal y el
   tutorial en inglés, HowACodexIsMade; carpetas hermanas de esta). Un códice sin remoto recibe el commit sin push
   y no se publica (tampoco uno sin `[web] url`). Mira si en `C:\Users\fsancho\Proyectos` ha aparecido otro códice (tiene `libro.toml` y
   `sistema.toml`): si es así, pregunta al autor si se añade a la lista (de `CLAUDE.md` y de `propagar.sh`).
3. **`git status` en Codicarium**: hay sesiones en paralelo. Añade solo los ficheros de ESTE cambio (nunca
   `git add -A` aquí): nada de `portal/cabecera/*`, `_antiguos/portal_cabecera/`, `llm.toml` ni ficheros ajenos.

## Pasos

```bash
# 1. commit y push en Codicarium (solo los ficheros del cambio; mensaje en español, qué y por qué)
git add <ficheros> && git commit -m "…

Co-Authored-By: …" && git push

# 2. qué cambiaría en cada códice (opcional, si el cambio es grande o dudoso)
bash .claude/skills/propagar-y-publicar/propagar.sh lista

# 3. aplicar, con commit y push en cada códice
bash .claude/skills/propagar-y-publicar/propagar.sh aplicar "Sistema al día: <lo mismo que el commit de Codicarium, resumido>

Co-Authored-By: …"

# 4. publicar las webs (las que tienen [web] url). Los TUTORIALES no van a GitHub Pages en su repositorio: el español
#    (el códice de ejemplo de Codicarium, codicarium.eu/tutorial/) lo rehace la acción «Portal» al hacer push en
#    Codicarium, y el inglés (HowACodexIsMade, codicarium.eu/en/tutorial/), la misma acción, que propagar.sh lanza
#    (`gh workflow run portal.yml`) cuando le toca publicarlo
bash .claude/skills/propagar-y-publicar/propagar.sh publicar            # todas
bash .claude/skills/propagar-y-publicar/propagar.sh publicar NetLogo    # solo una

# 5. comprobar que la web publicada ya lo sirve (un texto nuevo de un fichero que haya cambiado)
bash .claude/skills/propagar-y-publicar/propagar.sh comprobar "Copiar para un chat" md/asistente.js
```

Los pasos 3 y 4 tardan varios minutos (publicar rehace el paquete de prácticas si está desfasado): `timeout` de
600000 ms o en segundo plano.

## Qué vigilar en la salida

- **SALTADO: tiene cambios sin guardar**: el autor tiene trabajo a medias en ese códice. No se toca: se le dice y se
  deja para más tarde (nunca un commit de su trabajo ajeno al cambio).
- **SIN COMMIT: hay conflictos**: el códice y el sistema cambiaron el mismo fichero; queda la versión nueva al lado
  (`*.sistema-nuevo`). Se resuelve mirando las dos y se avisa al autor; si el cambio del códice debería ser del
  sistema, `devolver_al_sistema.jl`.
- **SIN COMMIT: no dice «Hecho»**: un error; leer la salida entera.
- La propagación rehace también la línea `var LIBRO` de `md/tema.js` de cada códice y su portada: es normal verlas en
  el diff.

## Al terminar

Informar al autor, en español: el commit de Codicarium, el de cada códice (o por qué se saltó), las webs publicadas y
comprobadas, y lo que no se pudo probar. Si un paso no se hizo, decirlo.

## Mantener esta skill

Si el ciclo cambia (un códice nuevo, otra herramienta de publicar, un paso que faltaba), se actualiza esta skill y
`propagar.sh` en el mismo cambio, y se le dice al autor.

# Markdeep para VS Code

Resaltado de sintaxis para documentos [markdeep](https://casual-effects.com/markdeep/)
(Markdown dentro de ficheros `.html`), con las extensiones de `md/markdeep-plus.js`:

- **Markdown**: títulos, negrita, cursiva, listas, enlaces, tablas, citas (la gramática de
  Markdown de VS Code).
- **Bloques `!!!`**: el tipo (`def`, `ejemplo`, `code`, `att`...) con un color por tipo, la
  etiqueta (`#`, `#etiqueta`) y el título. El cuerpo sangrado (aunque lleve 4 espacios) se
  resalta como texto, no como código.
- **Pestañas** `:::tabs` y `:::tab:Título`.
- **Fórmulas** `$...$`, `$$...$$`, `\(...\)` y `\[...\]`, con los comandos de LaTeX (dentro, `_`
  y `*` no se toman como cursiva).
- **Referencias de markdeep-plus**: `$^#$`, `$^{#etiqueta}$`, `[[#etiqueta]]`.
- **Código**: los bloques ejecutables se resaltan según su lenguaje, la primera palabra de la valla
  (`~~~~ Julia live`, con la extensión de Julia instalada; `~~~~ Python live`, `~~~~ JS live`); los
  demás, como bloques de código.
- **Etiquetas HTML** sueltas en el texto (`<details>`, `<center>`...) y la primera línea de
  cabecera (`<meta ...><script ...><plaintext>`), como HTML.
- Plegado por sangría (cada bloque `!!!` se puede plegar) y `Ctrl+/` comenta con `<!-- -->`.

## Instalación

Desde esta carpeta (en cada ordenador):

    julia construir.jl                                  (genera markdeep-X.Y.Z.vsix; ya está generado)
    code --install-extension markdeep-0.1.0.vsix

y recarga VS Code. Para actualizarla tras cambiar las gramáticas: sube `version` en
`package.json`, `julia construir.jl` y vuelve a instalar.

## Qué ficheros son markdeep

Los `.md.html` se reconocen solos. Para los `.html` normales, en los ajustes de usuario
(`settings.json`), con patrones de ruta (gana el patrón más largo):

    "files.associations": {
        "*.html": "html",
        "*.md.html": "markdeep",
        "**/MiLibro/**/*.html": "markdeep",
        "**/MiLibro/Julia/Practicas/Presentacion/*.html": "html"
    }

o, en un proyecto concreto, en su `.vscode/settings.json`: `"files.associations": {"*.html": "markdeep"}`.
También se puede cambiar a mano con el selector de lenguaje de la barra de estado (abajo a la
derecha): "Markdeep".

## Colores

Los colores de cada tipo de bloque se definen en `settings.json` (`editor.tokenColorCustomizations`),
con los ámbitos `keyword.control.markdeep.bloque.<tipo>` (por ejemplo, `...bloque.def`),
`entity.name.label.markdeep`, `markup.heading.markdeep.titulo`, `string.other.math`,
`support.function.math.markdeep` y `support.variable.markdeep.referencia`.

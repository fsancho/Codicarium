# Plan del repositorio del sistema

Documento de trabajo. Al cerrar un punto, marcarlo (`[x]`) con la fecha y lo que se decidió.

## 1. Separación del libro de IA (28-11-2026)

- [x] Repositorio creado con `nuevo_libro.jl --ejemplo` desde el libro de IA: los 152 ficheros del sistema (idénticos a
      los del libro de Lógica) y el libro de ejemplo del tutorial como banco de pruebas. Sin commit todavía.
- [x] El nombre, solo en `sistema.toml` (`nombre`, provisional); `nombre_sistema()` y el hueco `{{sistema}}` del esqueleto.
- [x] Textos del sistema que daban por hecho que el origen era un libro (`CONVENCIONES.md`, `herramientas/README.md`,
      `actualizar_sistema.jl`, el LEEME del esqueleto, el README de la extensión de VS Code).
- [x] `devolver_al_sistema.jl`: trae a este repositorio los arreglos del sistema hechos en un libro (probado con un libro
      de prueba: trae, conserva las líneas propias del sistema en `md/tema.js`, deja los conflictos como `*.del-libro` y
      apunta lo traído en el registro del libro).
- [x] `actualizar_sistema.jl --registrar`: para un libro sin registro de lo instalado (el de IA, que era el origen).
- [x] Los documentos de diseño del libro de IA (`PLAN_PANEL`, `PLAN_SISTEMA_JULIA`, `PLAN_ITINERARIOS`,
      `PLAN_ASISTENTE`), copiados a `diseno/` (en IA se quedan como historia).
- [x] Primer commit (29-11-2026). [ ] Repositorio en GitHub (cuando lo diga el autor; ¿cuenta y visibilidad?).
- [~] Llevar los cambios de hoy a los dos libros: Lógica HECHO (29-11-2026, con su `CLAUDE.md`); IA (`--registrar
      --aplicar`, cuando no tenga trabajo a medias). Después, en el `CLAUDE.md` de cada uno, decir que el sistema viene
      de aquí (el de IA dice aún que es el origen).
- [ ] Sacar los libros de Nextcloud, de uno en uno y moviendo la carpeta entera (no clonando: `llm.toml`, `JuLIus/`,
      `publicar/` y lo que no esté en git van con ella); revisar las rutas de los `CLAUDE.md`, el `.code-workspace` y la
      memoria de Claude Code (va por carpeta).

## 2. El sistema

- [ ] El prefijo `IAJ_` de las variables de entorno (`IAJ_LLM_CONFIG`, `IAJ_PUERTO_LIBRO`, `IAJ_SIN_ACOMPANANTES`…, unos
      30 ficheros) viene del libro de IA: cambiarlo por uno neutro (sin el nombre provisional), aceptando el antiguo
      durante un tiempo.
- [ ] Revisar que no quedan ejemplos de IA en los textos del sistema (comentarios con `Julia/IALib`, IAIC…).
- [x] (29-11-2026, hecho) En el libro de Lógica, `herramientas/migracion/migrar_md2.jl` es propio del libro pero está en una carpeta del
      sistema: pasarlo a `herramientas/libro/` (lo señala `devolver_al_sistema.jl` como «nuevo en el libro»).

## 3. El portal de libros

- [ ] Ficha de cada libro: el `libro.json` que ya generan los libros (título, autor, licencia, edición, web, bloques…),
      con lo que falte para el portal (portada, área, idioma, nº de conceptos y de bloques ejecutables, prácticas).
- [ ] El portal (`portal/`, la web de este proyecto): qué es el sistema, la lista de libros (leyendo sus fichas desde
      sus webs) y una página para autores (cómo empezar un libro).
- [ ] Mapa de conceptos entre libros: unir los conceptos que coinciden (resolución, búsqueda, unificación…) e itinerarios
      que crucen libros.

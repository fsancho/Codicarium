# Qué es del sistema y qué es de cada libro

Documento de diseño (29-11-2026). El sistema sirve a varios libros: lo que es GENERAL (las herramientas para mantener el
libro, el servidor, el motor de las páginas, del mapa y de los cursos, el panel) viaja a todos; lo que es de UN LIBRO
(su contenido, pero también su aspecto, sus scripts, sus tareas o sus modelos) no viaja nunca, y el sistema lo LEE de
sitios fijos. Aquí se fija esa frontera, fichero a fichero, y se apuntan los sitios donde todavía está mal trazada.

La regla que gobierna todo lo demás:

> Un fichero es del sistema o del libro, nunca de los dos. Si un libro necesita algo distinto, el sistema le ofrece un
> PUNTO DE PERSONALIZACIÓN (un dato de `libro.toml`, una carpeta reservada, un fichero «`_libro`») y el libro lo
> usa sin tocar ningún fichero del sistema. Editar un fichero del sistema desde un libro es un ARREGLO del sistema (se
> devuelve con `devolver_al_sistema.jl`), no una personalización.

Si un libro edita un fichero del sistema para personalizarlo, cada actualización le deja un `*.sistema-nuevo` que hay que
juntar a mano, para siempre. Que un libro necesite hacerlo indica que falta un punto de personalización.

## 1. Las capas

| Capa | Qué es | Dónde | Viaja | Lo escribe |
|---|---|---|---|---|
| **Sistema** | motor de las páginas, servidor, mapa y cursos, panel, herramientas | lo que lista `sistema.toml` (`incluir` menos `excluir`) | sí (`actualizar_sistema.jl`) | este repositorio |
| **Personalización del libro** | datos, aspecto, scripts, tareas, modelos, servidores acompañantes | `libro.toml`, `md/libro/`, `herramientas/libro/`, `herramientas/panel/*_libro.json` | no | el autor del libro |
| **Contenido** | capítulos, código, registros (conceptos, referencias, imágenes, cursos…), portada | `Temas/`, `Julia/…` (salvo `Julia/Servidor`), `Mapa/*.json`, `Cursos/<id>/`, `Bibliografia/`, `img/`, `index.html` | no | el autor (y lo que propone un modelo, revisado) |
| **Derivados** | lo que una herramienta genera a partir del contenido | `md/ayuda_julia.js`, `md/asistente_indice.js`, `Mapa/*.js`, `*.salidas.js`, registros de las herramientas… | no | las herramientas (panel, «Poner al día») |
| **Personal** | la configuración de cada persona | `llm.toml`; la lista de sus libros, `~/.libros-vivos/biblioteca.json` | nunca (ni a git) | cada persona |
| **Aplicación** | la puerta de entrada del autor: el Scriptorium (ver, crear y abrir códices, poner al día su sistema) | `biblioteca/`, `scriptorium.bat`, `scriptorium.sh` (solo en este repositorio, que es lo que se instala) | no (no es de ningún libro) | este repositorio |
| **Portal** | la biblioteca de códices del sistema: su catálogo (las fichas `libro.json` que publica cada libro) y la página para autores | `portal/` (`biblioteca.toml`; `libros.toml`, la lista; `paginas/`; la web generada, `portal/web/`, fuera de git) | no | este repositorio |
| **Motor de las bibliotecas** | lo que hace la web de cualquier biblioteca de códices (PLAN.md §9) | `portal/motor/` (`generar.jl`, la plantilla, las pestañas comunes, los conceptos comunes, `nueva_biblioteca.jl` y su esqueleto) | no (cada biblioteca lo trae con su acción) | este repositorio |

La APLICACIÓN es este repositorio instalado en el ordenador del autor: de él salen los libros nuevos y las
actualizaciones del sistema. Por eso el Scriptorium no está en `sistema.toml`: no va dentro de cada libro, sino al lado de
todos (PLAN.md §3, fase 1). Cada libro sigue teniendo SU panel, en su copia del sistema; la biblioteca solo lo arranca.

Los derivados que caen dentro de carpetas del sistema están en `excluir` de `sistema.toml`.

## 2. Los puntos de personalización

Lo que un libro puede cambiar sin tocar el sistema:

| Qué | Cómo | Lo aplica |
|---|---|---|
| Título, autor, licencias, año, idioma, nombre en clave, web | `libro.toml`, `[libro]` y `[web]` | lo leen servidor, panel y herramientas; lo que va en ficheros estáticos lo escribe «Aplicar la configuración del libro» (`aplicar.jl`): la línea `var LIBRO` de `md/tema.js` y el pie de `Mapa/index.html` (las `lineas_del_libro` de `sistema.toml`) y las líneas de la portada |
| Carpetas del código | `libro.toml`, `[codigo]` | `carpeta_codigo`; en el navegador, `window.LIBRO.librerias` |
| **Aspecto: estilos propios** | `libro.toml`, `[web] estilos = ["md/libro/estilo.css"]` | `md/tema.js` los carga en todas las páginas, DESPUÉS de `newsmag2.css`: pueden redefinir las variables de `:root` (colores, anchos, letras) o cualquier regla. NUEVO (29-11-2026) |
| **Aspecto: color de acento** | `libro.toml`, `[estilo] acento` y `acento_suave` (página «Configuración») | `aplicar.jl` → `var LIBRO` (las páginas) y el `<style>` de `Mapa/index.html` (el mapa no carga `tema.js`). NUEVO (29-11-2026) |
| Scripts propios en las páginas | `libro.toml`, `[web] scripts` | `md/tema.js`, tras los del sistema y antes de markdeep; las piezas de `md/libro/piezas/`, `md/piezas.js`, solo en las páginas que las usan |
| Ficheros propios de las páginas (scripts, estilos, letras, imágenes de otro proyecto) | la carpeta `md/libro/` (excluida en `sistema.toml`) | se citan desde `[web] scripts` y `[web] estilos`. NUEVO (29-11-2026) |
| Opciones de una página concreta | antes de `tema.js`: `markdeepOptions`, `markdeepPlusOptions`, `libroLive` | markdeep y los scripts de `md/` |
| Modelos de lenguaje de cada herramienta, descripción para el asistente | `libro.toml`, `[modelos]` y `[asistente]` | las herramientas y el asistente |
| Otro servidor que usan las páginas | `libro.toml`, `[[servidores]]` | `arrancar.jl`, `empaquetar.jl`, `preparar_usb.jl` |
| Piezas y tareas propias del panel | `herramientas/panel/piezas_libro.json`, `tareas_libro.json` | el panel |
| Herramientas propias | `herramientas/libro/` | tareas de `tareas_libro.json` |
| Qué no se publica | `libro.toml`, `[web] excluir` | `publicar.jl` |

## 3. Inventario por carpeta

**`md/`: el motor de las páginas.** Es sistema todo salvo:
- `md/libro/` (personalización);
- `md/ayuda_julia.js` y `md/asistente_indice.js` (derivados).

Dentro del sistema:
- **Estilo:** `newsmag2.css`, el estilo de las páginas, con las variables del libro en `:root`. Su complemento es `index.css` (portada y cursos), más los CSS de cada componente: `ejecutable`, `ayuda`, `asistente` y `autoevaluacion`. Todos usan `var(--acento)`, sin colores fijos desde el 29-11-2026.
- **Scripts:** `tema.js` (el tema, que los carga todos, sin parar la página; al publicar, juntos en `sistema.js` y `lector.js`), `markdeep-plus.js`, `ejecutable.js`, `ayuda.js`, `cursos.js`, `plegables.js`, `movil.js`, `creditos.js`, `referencias.js`, `asistente.js` y `autoevaluacion.js`.
- **Copias de terceros:** `markdeep2.min.js`, `cytoscape.min.js` y `plotly.min.js`.

**`Mapa/`: el motor del mapa y de los cursos montados.**
- **Sistema:** `index.html`, `mapa.js`, `mapa.css`, `itinerario.js`, `curso.html`, `curso.js`, `curso.css` y `plan_curso.js`. `Mapa/index.html` lleva dos líneas del libro (el pie de licencia y los colores), que escribe `aplicar.jl`.
- **Contenido:** `conceptos.json`, `itinerarios.json`, `pegamentos.json` y `resumenes.json`.
- **Derivados:** los `*.js` de los JSON y `secciones.json/.js`.

**`Julia/Servidor/`: el servidor del libro.** Es sistema todo salvo `Manifest.toml` y `VERSION`, que son de cada instalación.
- `llm/LLM.jl` es el cliente de modelos de lenguaje del sistema (desde el 09-12-2026; antes, copia de una librería del libro de IA, que ahora lo carga y lo amplía): ver §4.
- `index.html` es la página para el lector «Ejecutar el código de las páginas»: es sistema, pero enlaza `../empieza.html`, que es contenido de un libro (§4).

**`herramientas/`: el mantenimiento.** Es sistema todo salvo:
- `herramientas/libro/` y `panel/*_libro.json` (personalización);
- los registros y resultados de las herramientas (derivados, en `excluir`).

**`Cursos/`:** `README.md` es sistema; cada `Cursos/<id>/` es contenido.

**Raíz:**
- **Sistema:** `empaquetar.jl` y `sistema.toml`.
- **Personalización:** `libro.toml`.
- **Contenido:** `index.html` (la portada; `aplicar.jl` escribe en ella el título, el subtítulo y el autor), `LICENSE`, `LICENCIA.md`, `Project.toml`, `llm.toml.ejemplo` (desde el 09-12-2026: `al_libro` de `sistema.toml`; uno neutro en el esqueleto) y el `CLAUDE.md` del libro.
- **Personal:** `llm.toml`.

**El esqueleto de un libro nuevo** (`herramientas/nuevo_libro/esqueleto/`): es sistema, pero lo que contiene es el CONTENIDO inicial de un libro. Se copia una vez y después es del libro.

## 4. Donde la frontera aún está mal trazada

Resuelto el 29-11-2026:
- **El aspecto no se podía personalizar.** `newsmag2.css` era el único estilo y un libro tenía que editarlo. Ahora hay `[web] estilos` y `[estilo] acento` (§2).
- **No había sitio para los ficheros propios de las páginas.** Lógica tiene `md/julius/` y `md/libro/julius-libro.js`, que `devolver_al_sistema.jl` señala en cada pasada como «nuevos en el libro». Ahora `md/libro/` está reservada y excluida. Lógica tiene que pasar `md/julius/` a `md/libro/julius/` y cambiar sus rutas en `[web] scripts`, porque sus scripts cargan letras y estilos con rutas relativas a su carpeta.
- **Colores fijos.** Unos 50 sitios en los CSS de `md/` y `Mapa/`, más los estilos del grafo en `mapa.js`, repetían el azul del acento en lugar de usar `var(--acento)`. Cambiar el acento los habría dejado a medias. Ahora:
  - las transparencias son `color-mix(in srgb, var(--acento) N%, transparent)`;
  - los tonos claros son mezclas con blanco;
  - el azul de los enlaces es una variable nueva, `--color-enlace`;
  - el grafo lee el acento de la página al dibujarse.
- **El orden de las hojas.** Los componentes (`ejecutable.css`, `asistente.css`…) cargan su hoja cuando les toca, a veces después de la del libro, y una regla del libro perdería a igual especificidad. `tema.js` vigila `<head>` y devuelve las hojas del libro al final.
- **Restos del libro de IA en el sistema:** valores por defecto, prompts, el autor de las imágenes, ejemplos… Ver `PLAN.md`, §2.

Abierto (decisiones del autor; también en `PLAN.md`):
- **Componentes de un libro dentro del estilo del sistema.** La sección 14 de `newsmag2.css`, «Líneas temporales» (`.crono`, con épocas `primavera` e `invierno`), solo la usaba el capítulo de Historia de la IA. RESUELTO (10-12-2026): pasó a `md/libro/crono.css` del libro de IA, cargada con `[web] estilos`; la sección 14 de `newsmag2.css` es ahora la navegación entre capítulos, el pie de licencia, los créditos de las imágenes y las referencias, que ya estaban allí sin título. Si otro códice necesita líneas temporales, se hará un componente general (sin las épocas de la IA, con sus nombres como datos).

  Hay que buscar otros casos parecidos al revisar cada CSS.
- **`Julia/Servidor/llm/LLM.jl` y `Prob.jl`** eran librerías del libro de IA copiadas al sistema. RESUELTO (09-12-2026): el sistema tiene su propio cliente, reducido (configuración, mensajes, `ModeloAPI`, `ModeloGuion`, `ModeloGrabado`, salida estructurada), sin `Prob.jl`; el libro de IA lo carga desde `Julia/IALib/LLM.jl` y le añade lo didáctico.
- **Los prompts** del pegamento, los resúmenes, los usos y la autoevaluación llevan ejemplos *few-shot* de IA. DECIDIDO (09-12-2026): se quedan; funcionan como ejemplos de OTRO tema y están ajustados con la evaluación de modelos. Solo si un códice diera peores resultados, se harían configurables.
- **LLAMUS** (Universidad de Sevilla) era el servidor por defecto en `llm.toml.ejemplo` y en la ayuda de la página «Configuración». RESUELTO (09-12-2026): el ejemplo es de cada códice (el del esqueleto, neutro: Ollama local) y la ayuda, neutra.
- **El prefijo `IAJ_`** de las variables de entorno y la carpeta personal `~/.iajulia`.
- **`Julia/Servidor/index.html` enlaza `../empieza.html`**, una página que solo tiene el libro de IA. O se declara en `libro.toml` (`[web] empieza`, que ya usa `empaquetar.jl` a su manera), o pasa a ser una página del sistema con lo que es común a todos los libros.
- **El idioma:** `libro.toml` tiene `idioma`, pero los textos del sistema (páginas, panel, prompts) están en español. Hasta que haya un libro en otro idioma, se deja así; cuando lo haya, un fichero de textos por idioma.
- **El lenguaje del código:** `[codigo] lenguaje` existe, pero el servidor, la ayuda y las huellas solo saben de Julia. Un libro en Python necesitaría un ejecutor por lenguaje (la propuesta de la plataforma).
- **La portada** es contenido, pero `aplicar.jl` escribe en ella el título, el subtítulo y el autor, que reconoce por patrones. Funciona; sería más limpio que la portada leyera `window.LIBRO`, como la barra superior.

## 5. Al añadir algo al sistema

1. ¿Es igual para cualquier libro? Entonces es sistema y no lleva nada de un libro concreto: ni rutas, ni títulos, ni ejemplos de su tema, ni colores fijos (`var(--…)`).
2. ¿Algún libro querrá cambiarlo? Entonces necesita un punto de personalización: un dato de `libro.toml` con valor por defecto (en `CONFIGURACION_POR_DEFECTO` de `Julia/Servidor/src/configuracion.jl` y en la página «Configuración» del panel), o un fichero o carpeta del libro (y su línea en `excluir` de `sistema.toml`).
3. ¿Genera algo a partir del contenido? Entonces es derivado: a `excluir`, con su pieza en el panel.
4. ¿Cae dentro de una carpeta del sistema y es de un libro? Entonces va en la carpeta reservada (`md/libro/`, `herramientas/libro/`), nunca suelto.

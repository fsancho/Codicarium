# Repositorio del sistema de códices — contexto para Claude Code

Aquí vive el SISTEMA con el que Fernando Sancho Caparrini hace sus códices (libros que se recorren de muchas formas; antes, «libros vivos»; separado del libro de IA el
28-11-2026). Las convenciones de un libro hecho con él, que también rigen al tocar el sistema:

@herramientas/CONVENCIONES.md

## Este repositorio

- **El nombre** (decidido el 30-11-2026) está SOLO en `nombre` de `sistema.toml` (y en el del repositorio de GitHub, en el de la
  carpeta, `C:\Users\fsancho\Proyectos\Codicarium`). Los libros hechos con el sistema se llaman CÓDICES; el sistema es el taller que los hace. No lo escribas en
  ningún otro sitio: en los textos, «el sistema»; si algo necesita mostrarlo, que lo lea con `nombre_sistema(raiz)`
  (`herramientas/nuevo_libro/sistema_libro.jl`; en el esqueleto de un libro nuevo, el hueco `{{sistema}}`).
- **Qué es sistema**: lo que lista `sistema.toml` (incluir menos excluir). Es lo que se propaga a los libros con
  `actualizar_sistema.jl`. El resto de la raíz es de este repositorio y no viaja: `README.md`, `CLAUDE.md`, `PLAN.md`,
  `diseno/`, las skills de Claude Code de ESTE repositorio (`.claude/skills/`: `propagar-y-publicar`, `probar-en-navegador`, `crear-un-codice`; se ponen al
  día cuando cambia el procedimiento que describen; las que empiezan por `codice-`, en cambio, son del SISTEMA y viajan
  a los códices: `codice-presentaciones` y `codice-figuras-y-piezas`, que se ponen al día en el mismo cambio que toque
  lo que cuentan), sus herramientas de prueba (`pruebas/`: Chrome sin ventana y un
  modelo de lenguaje falso), la APLICACIÓN Scriptorium (`biblioteca/` y sus lanzadores `scriptorium.bat` y `scriptorium.sh`: la puerta de entrada del
  autor, que crea y abre libros; este repositorio es lo que se instala), el PORTAL de libros (`portal/`, la
  biblioteca de códices del sistema: su lista de fichas, sus pestañas y el registro de los conceptos comunes a sus
  códices, que se revisa en la página «Conceptos comunes» del Scriptorium), el MOTOR de las bibliotecas de códices
  (`portal/motor/`: el generador de su web estática, sus pestañas comunes y el esqueleto de una biblioteca nueva; cada
  biblioteca, en su repositorio, se lo trae con su acción de GitHub: PLAN.md §9) y el LIBRO DE EJEMPLO (`libro.toml`, `index.html`, `Temas/`, `Julia/Librerias`, `Julia/Practicas`,
  `Mapa/*.json`, `Cursos/`, `Bibliografia/`, `img/`), que es el banco de pruebas: todo cambio del sistema se prueba aquí
  (panel, servidor, la página en el navegador) antes de propagarlo.
- **Nada propio de un libro concreto** entra en el sistema (ni rutas, ni títulos, ni ejemplos de IA o de Lógica): se lee
  de `libro.toml`. Si una herramienta solo sirve a un libro, va en `herramientas/libro/` de ese libro.
- **Los libros que lo usan** (cada uno con su `CLAUDE.md`):
  - *Inteligencia Artificial en Julia*: `C:\Users\fsancho\Proyectos\InteligenciaArtificial` (el origen del sistema; en Nextcloud hasta el 10-12-2026; desde el
    29-11-2026 tiene su registro de lo instalado, como cualquier otro libro). Para un libro sin registro, la primera
    vez: `actualizar_sistema.jl <libro> --registrar`.
  - *Lógica Informática*: `C:\Users\fsancho\Proyectos\LogicaInformatica` (en Nextcloud hasta el 10-12-2026).
  - *Fractales y Procesos Iterados* (FYPI): `C:\Users\fsancho\Proyectos\FYPI` (importado de LaTeX; fuentes en un
    repositorio privado y la web en otro público).
  - *NetLogo. Una herramienta de modelado*: `C:\Users\fsancho\Proyectos\NetLogo` (en migración desde LaTeX, desde el
    02-12-2026).
  - *Introducción a la Inferencia Causal*: `C:\Users\fsancho\Proyectos\IntroInferenciaCausal` (importado de LaTeX; la
    carpeta `C:\Users\fsancho\Proyectos\InferenciaCausal` es solo el LaTeX de origen, no un códice; fuentes en un
    repositorio privado y la web en otro público desde el 16-12-2026).
  - *How a codex is made*: `C:\Users\fsancho\Proyectos\HowACodexIsMade` (el tutorial en INGLÉS, traducción del códice de
    ejemplo: fase 3 de `diseno/PLAN_IDIOMAS.md`; en la lista desde el 18-12-2026; repositorio público `https://github.com/fsancho/HowACodexIsMade` y web en
    `https://codicarium.eu/en/tutorial/`, que hace la acción del portal de este repositorio).
  - *Teoría de la Computabilidad*: `C:\Users\fsancho\Proyectos\TeoriaDeLaComputabilidad` (de cuatro entradas en
    markdeep 1, desde el 21-12-2026; su código es SOLO JavaScript, sin Julia; fuentes en un repositorio privado y la web
    en otro público, `https://fsancho.github.io/Teoria-de-la-Computabilidad/`).
  - *Probabilidad con simulación*: `C:\Users\fsancho\Proyectos\ProbabilidadConSimulacion` (escrito como códice desde el
    principio, sin LaTeX de origen; en la lista desde el 25-12-2026; fuentes en un repositorio privado y la web en otro
    público, `https://fsancho.github.io/Probabilidad-con-simulacion/`).
  - *Algoritmos y complejidad*: `C:\Users\fsancho\Proyectos\AlgoritmosYComplejidad` (escrito como códice desde el
    principio, con la skill `crear-un-codice`; en la lista desde el 25-12-2026; fuentes en un repositorio privado y la web en
    otro público, `https://fsancho.github.io/Algoritmos-y-complejidad/`).
  - *Sistemas dinámicos y caos*: `C:\Users\fsancho\Proyectos\SistemasDinamicosYCaos` (escrito como códice desde el
    principio, con la skill `crear-un-codice`; en la lista desde el 26-12-2026; fuentes en un repositorio privado y la web en
    otro público, `https://fsancho.github.io/Sistemas-dinamicos-y-caos/`).
  - *Información y criptografía*: `C:\Users\fsancho\Proyectos\InformacionYCriptografia` (escrito como códice desde el
    principio, con la skill `crear-un-codice`; en la lista desde el 26-12-2026; fuentes en un repositorio privado y la web en
    otro público, `https://fsancho.github.io/Informacion-y-criptografia/`).
  Al propagar, SIEMPRE a todos los de esta lista.
  Al cambiar el sistema: probarlo aquí, `actualizar_sistema.jl <libro>` (la lista) en cada libro y, con permiso del
  autor, `--aplicar` (exige git limpio en el libro: si tiene trabajo a medias, se deja para más tarde).
- **Arreglos hechos en un libro**: se traen con `devolver_al_sistema.jl <libro> [--aplicar]` (deja los conflictos como
  `*.del-libro`) y se propagan a los demás.
- Este repositorio está FUERA de Nextcloud a propósito (el cliente de sincronización bloquea ficheros y sincroniza `.git`
  a trozos): su copia de seguridad es git, con su remoto en GitHub: `https://github.com/fsancho/Codicarium` (PÚBLICO desde el
  30-11-2026: nada de lo que se suba puede llevar claves ni datos personales; `llm.toml` y `~/.libros-vivos/` nunca
  entran). El nombre del repositorio de GitHub sigue al del sistema: si este cambia, se renombra (GitHub redirige).
- **Dos idiomas en la documentación** (decidido el 18-12-2026): `README.md` (inglés) y `README.es.md`;
  `herramientas/CONVENCIONES.md` y su traducción `herramientas/CONVENTIONS.md` (la importa el `CLAUDE.md` de un códice en
  inglés). Al cambiar uno, el otro en el mismo cambio.
- Commit y push solo cuando el autor lo pida. Lo retirado, a `_antiguos/`.
- Pendientes y decisiones abiertas: `PLAN.md`.

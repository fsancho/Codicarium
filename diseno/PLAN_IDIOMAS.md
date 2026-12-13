# El sistema en varios idiomas (planificación)

Documento de trabajo, del 13-12-2026: cuánto costaría tener el SISTEMA en español e inglés (no los códices: su idioma
es cosa de cada autor), para que sirva a más autores y se pueda presentar fuera (p. ej. en JuliaCon). Las decisiones
abiertas van como casillas: `[ ]` abierta, `[~]` en estudio, `[x]` decidida (con la decisión y la fecha); su resumen,
en `PLAN.md` §8.

## 1. La idea en una frase

Lo caro no es traducir: es PREPARAR el sistema para tener dos idiomas. Hoy cada texto visible está escrito en el
código (unas 3.000 cadenas en unos 200 ficheros) y parte de lo que escribe el autor está en español (`!!!teorema`,
`compartir()`, `[codigo] librerias`…). Con eso hecho, traducir es rápido; lo que queda para siempre es el
MANTENIMIENTO: cada texto nuevo, dos veces.

## 2. Lo medido (13-12-2026)

Medido sobre lo que está en git: cadenas con texto en español en el código (las que ve alguien) y palabras del texto
de los documentos.

| Parte | Qué hay | Volumen |
|---|---|---|
| Lo que ve el LECTOR: `md/` (scripts de las páginas), `Julia/Servidor`, motor del mapa | botones, avisos, ejecutores, asistente, mapa, cursos | ~650 cadenas, ~6.000 palabras |
| Las herramientas del AUTOR: panel, Scriptorium, mensajes de `herramientas/` | páginas, tareas y piezas, errores | ~2.300 cadenas, ~25.000 palabras |
| Instrucciones a los modelos de lenguaje (conceptos, resúmenes, pegamento, preguntas, usos, asistente) | | ~2.600 palabras |
| Plantilla de un códice nuevo y paquete de prácticas (LEEME, ejemplo pequeño, `arrancar.bat`) | | ~6.500 palabras |
| Portal (codicarium.eu, cuatro pestañas) | | ~7.500 palabras |
| Documentación (README, CONVENCIONES, README de herramientas) | | ~12.000 palabras |
| El tutorial (15 capítulos, creciendo) | | ~21.000 palabras |
| Comentarios del código | | ~45.000 palabras (no se traducirían) |

## 3. Lo que hay que construir, además de traducir

1. **Un sistema de traducción.** En el navegador, `t("clave")` con un catálogo por idioma (`md/`, panel,
   Scriptorium, mapa); en Julia, lo mismo para el servidor y las herramientas. Lo difícil son las cadenas que se
   componen con datos: plurales («1 fichero / 3 ficheros»), concordancias, HTML dentro del texto.
2. **Dos idiomas independientes.** El del CÓDICE (`[libro] idioma` de `libro.toml`, que ya existe) manda en lo que
   ve el lector: los botones de los bloques, «Figura / Figure», «Definición / Definition», la portada, los cursos, los
   avisos. El del AUTOR (una preferencia del Scriptorium) manda en el panel y las herramientas. Así, un autor
   hispanohablante puede escribir un códice en inglés.
3. **Lo que escribe el autor está en español**: los tipos de `!!!` y `{avanzado}`; la API de los bloques
   (`compartir`, `compartido`, `lienzo`, `deslizador`, `boton`, `cargar`, `figura`; `ModeloGrabado` en Julia); las
   claves de `libro.toml` y de los registros JSON. Decisión 8.2 de PLAN.md.
4. **Las instrucciones a los modelos**, una versión por idioma, y la respuesta en el idioma del códice.
5. **Lo que se genera**: la portada («Contenido», «Recursos», «Cursos que usan este libro»), «Capítulo N · Parte I»,
   las páginas de curso, el LEEME y el paquete de prácticas.
6. **Las comprobaciones**: un códice de ejemplo en inglés como banco de pruebas y una herramienta que avise de las
   claves sin traducir (una pieza más del panel).

## 4. El esfuerzo, por fases

En SESIONES de trabajo como las de diciembre de 2026 (unas horas de Claude cada una, con la revisión del autor). Son
órdenes de magnitud, no compromisos.

| Fase | Contenido | Sesiones | Tiempo del autor |
|---|---|---|---|
| **1. Un códice en inglés se lee en inglés** | sistema de traducción en el navegador; lo que ve el lector; markdeep y markdeep-plus en inglés; alias en inglés de lo que escribe el autor; portada y cursos | 4–6 | revisar la terminología (½ día) |
| **2. El autor trabaja en inglés** | panel, Scriptorium, mensajes de las herramientas, tareas y piezas, instrucciones a los modelos, plantilla y paquete | 8–12 | probar el panel en inglés (1–2 días) |
| **3. Documentación y tutorial en inglés** | README, CONVENCIONES y un tutorial inglés como códice aparte (*How a codex is made*) | 4–6 | revisar ~35.000 palabras (varios días) |
| **4. Portal bilingüe** | las pestañas en los dos idiomas; la Bibliotheca, con fichas de ambos | 1–2 | poco |
| **Total** | | **~17–26** | **~1–2 semanas repartidas** |

**Coste continuo**: cada cambio con textos visibles, un 15–25 % más (dos idiomas, el catálogo, probar los dos). Una
regla en CONVENCIONES y la comprobación de claves sin traducir.

Cada fase deja algo útil aunque no lleguen las siguientes: con la 1, alguien ya puede publicar un códice en inglés
aunque el panel siga en español.

## 5. Para JuliaCon

Bastarían las fases 1 y 2 y la parte del tutorial que se enseñe (la Parte I y «El código ejecutable», ~6.000
palabras), más el README en inglés: unas 15 sesiones, y la demostración funciona entera en inglés. Las fechas de la
convocatoria de JuliaCon 2027 no se han mirado: fijarlas antes de planificar.

## 6. Decisiones (resumen en PLAN.md §8)

- [ ] El nombre en inglés: *codex / codices* (lo natural). Scriptorium, Bibliotheca e Index rerum, en latín, sirven
      en los dos idiomas.
- [ ] Lo que escribe el autor. Recomendado: ALIAS en inglés solo para lo que se escribe en las páginas y el código
      (`!!!theorem`, `{advanced}`, `share()`, `canvas()`, `slider()`…); `libro.toml` y los JSON siguen en español,
      detrás de la página Configuración. La otra opción, alias también en las claves de configuración, dobla los casos
      y la documentación.
- [ ] El código fuente: identificadores y comentarios en español (recomendado): traducirlos es enorme, con riesgo de
      romper cosas y sin beneficio para el usuario; a quien contribuya le basta una guía en inglés.
- [ ] El tutorial en inglés: un códice aparte (recomendado; p. ej. codicarium.eu/en/…) o un «códice multilingüe»,
      una funcionalidad nueva que no se recomienda ahora.
- [ ] Si se hace, y cuándo: fases 1 y 2 antes de una charla; el calendario, según la convocatoria.

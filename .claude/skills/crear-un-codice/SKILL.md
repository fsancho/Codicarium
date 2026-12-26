---
name: crear-un-codice
description: Crear un códice ENTERO desde cero con Codicarium, de la propuesta de índice a la web publicada y enlazada con el resto de la biblioteca (capítulos con la ruta problema → idea → experimento → teoría → verificación, librerías, piezas, prácticas, mapa de conceptos, resúmenes, preguntas, referencias, portada, repositorios, conceptos comunes, «Pruébalo», itinerarios). Es el plan de trabajo con el que se hicieron «Probabilidad con simulación», «Algoritmos y complejidad», «Sistemas dinámicos y caos» e «Información y criptografía», con sus revisiones, sus precauciones y los guiones que ahorran trabajo. Úsala cuando el autor pida un códice nuevo sobre un tema, o uno de sus tramos (el mapa de un códice ya escrito, meterlo en el portal…).
---

# Crear un códice

De una idea («hagamos uno de…») a la web publicada. El orden importa: cada paso usa lo que deja el anterior. Los guiones
están en `guiones/`; `<códice>` es la carpeta del códice (hermana de esta) y `<trabajo>`, una carpeta del scratchpad.

**Permisos.** Commit, repositorios, push y publicar, solo si el autor lo ha pedido. «Hazlo entero» los cubre para ese códice
y para lo que hay que tocar en el portal; no para otras cosas. Revisar en su nombre (aceptar en la bandeja), igual.

**Siempre:** `CODICE_LLM_CONFIG=<Codicarium>/pruebas/sin_modelo.toml` y `GKSwstype=100`; nunca el `llm.toml` del autor, ni su
panel (8200), su servidor (8100) o su Scriptorium (8090). Puertos propios: 8217 (panel), 8231–8233 (páginas).

## 1. Decidir qué libro es

1. **Qué une el libro**: un hilo que quepa en una frase («cuánto cuesta encontrar una respuesta»). Si no sale, el tema es un
   temario, no un libro.
2. **Índice**: de 12 a 16 capítulos en 4–6 partes. Cada capítulo, UNA pregunta concreta que se entiende sin vocabulario
   técnico («¿por qué bastan 23 personas?»), y la teoría que la contesta. Título de la pregunta, no de la teoría.
3. **Orden**: cada capítulo usa solo lo anterior. Escribir la tabla problema / teoría / librería / pieza.
4. **Enlaces con la biblioteca**: qué conceptos comparte con los demás códices, y qué NO se repite porque ya está en otro.
5. **Apéndices**: las matemáticas que se usan; la herramienta (medir, simular…) en Julia; qué hay más allá.

Proponerlo al autor (salvo que haya pedido seguir sin esperar) y escribir un capítulo PILOTO antes que los demás: fija el
tono, las piezas y el formato.

## 2. Crear la carpeta

`nuevo_libro.jl` (o el Scriptorium). Luego `Pkg.instantiate()` en `.` y en `Julia/Servidor`; `git init`. Rellenar
`libro.toml` (título, subtítulo, `nombre_clave`, `[asistente]`, `[portal] area` y `palabras`) y el `CLAUDE.md` del códice: hilo, ruta,
índice, tabla de librerías y decisiones de estilo (nombres en español de los términos, notación). El `Primer_Capitulo` del
esqueleto, a `_antiguos/`.

En `<trabajo>/plan.json`, el índice completo (formato, en `guiones/capitulos.py`): cada capítulo entra solo cuando existe.

## 3. Escribir los capítulos (de dos en dos)

**La ruta, siempre la misma:** El problema · La idea (se juega con una pieza, sin servidor; la idea, en `!!!observacion`) ·
Experimentar (ANTES de saber la respuesta; acaba en una pregunta) · La teoría (la idea en palabras y luego la demostración) ·
Verificar (fórmula contra experimento y, después, ROMPER una hipótesis y localizar qué paso falla) · Resultados (tabla) ·
De vuelta al problema · Más allá · Qué ganamos (una sola idea que recordar) · seis ejercicios (tres se corrigen solos) · Referencias.

Por capítulo: `Temas/<Cap>/index.html`, su librería (`Julia/Librerias`), su pieza (`md/libro/piezas`, con una base común,
`mesa.js`), su práctica. Al final, la **Introducción**: la ruta en pequeño con un ejemplo, y por qué está cada cosa.

**Cerrar cada tanda:** `guiones/cierre.sh <códice> <trabajo> <Cap> <Cap>` (registra, ejecuta bloques, ejercicios, prácticas,
choques de nombres y abre las páginas). Después, a mano:
- leer lo que IMPRIME cada bloque y contrastarlo con el texto que lo comenta (`salidas.py`): es el fallo más frecuente;
- mirar la imagen de la página entera; y las piezas, a 400 px (`piezas_movil.sh`).

**Estilo:** frases cortas y concretas; sin fórmulas hechas ni frases de anuncio; tratar de tú; genérico neutro («quien
juega», «una persona»); decimales con punto en las fórmulas; ningún número de capítulo; bloques de 70 columnas.

**Referencias:** los DOI, buscados, no recordados; `referencias.py` trae los datos y se MIRA que sean los del trabajo citado.

## 4. La revisión crítica (cuando está todo escrito)

Cuatro agentes de solo lectura, cuatro capítulos cada uno, a la vez. El encargo:

> Lee enteros estos capítulos como si fueras a dar clase con ellos. Busca: teoremas o demostraciones falsas o con un hueco;
> hipótesis que faltan; números del texto que no coinciden con los de `index.salidas.js`; afirmaciones históricas dudosas;
> piezas cuyo texto promete algo que no hacen; ejercicios con pruebas que dejan pasar una solución mala o rechazan una
> buena; cosas usadas antes de explicarlas. No edites nada. Cada hallazgo: fichero, frase exacta, qué falla, cómo se arregla.

Comprobar cada hallazgo antes de aplicarlo (algunos se equivocan). Los cambios, con `cambia.py <fichero> <cambios.txt>`
(sustituciones exactas; avisa si una no casa). Después, **volver a guardar los resultados de TODOS los capítulos** y releer sus salidas.

## 5. Mapa, resúmenes y preguntas

En este orden (cada uno necesita las anclas y los identificadores del anterior), desde la carpeta del códice:

1. `herramientas/indice/indice.jl` (sin él faltan las unidades de los apéndices) y `herramientas/mapa/actualizar_mapa.jl`.
2. **Mapa**: `<trabajo>/mapa.txt` (5–8 conceptos por capítulo; requisitos directos, siempre hacia atrás, con su porqué);
   `mapa.py <trabajo>` hasta que no avise; con `--escribe`; `conceptos_propuestos.jl importar`; `actualizar_mapa.jl --sin-anclas`.
   Los ALIAS son el glosario: concretos, nunca una palabra corriente.
3. **Resúmenes**: `resumenes.jl <todos los ids> --pedir=<trabajo>/res.md`; `res.txt` (50–150 palabras); `resumenes.py`;
   `resumenes.jl <ids> --respuestas=<trabajo>/res2.md --modelo=<quién>`. (Con `--capitulo` solo salen los que son requisito de otro.)
4. **Preguntas**: unas seis por capítulo, en `preg1.txt`, `preg2.txt`…; `preguntas.py`; `preguntas.sh … registrar`.
   Las incorrectas, errores que alguien cometería, cada una con su porqué.
5. **Juez**: `preguntas.sh … pedir-juez`; uno o dos agentes de OTRO modelo, sin acceso a las soluciones, que contestan y dicen
   si la pregunta es ambigua; `preguntas.sh … juez "quién"`. Las dudosas se reescriben y se vuelven a juzgar (hay que quitar
   el `juez` de su sección en el JSON: si no, no las pide; `--respuestas` no sustituye una pregunta ya guardada: se corrige en el JSON).

## 6. Lo que falta para publicar

1. `herramientas/bibliografia/verificar.jl` (tarda más de dos minutos: en segundo plano). Una «discrepancia» puede ser solo
   una inicial: se mira. Lo que no está en Crossref (una web), se abre.
2. **Portada**: `herramientas/imagenes/portada/pintar.mjs` a 300 y el original; el original, en `[web] excluir`; los dos, en
   `img/creditos.json` con la orden que los rehace; `[portal] portada`.
3. `[web] url` y `publicar_en`; `CLAUDE.md` y `LEEME.md` completos.
4. Panel propio (`CODICE_NO_NAVEGADOR=1 julia -O1 --startup-file=no herramientas/panel/panel.jl 8217`), `bandeja.py aceptar …`
   (si el autor lo ha delegado) y `poner_al_dia.jl` hasta «Nada desfasado».
5. `paginas.sh`: todas las páginas, y leer entero lo que marca el glosario. `probar_paquete.jl --local` (con `--project=Julia/Servidor`).
6. `git branch -m main` antes del primer push (`git init` puede dejar `master`). **Commit ANTES de publicar** (solo se publica lo que está en git). Buscar claves y correos. `gh repo create` del privado
   (fuentes) y del público (web); `github_pages.jl`; comprobar la web publicada abriendo un capítulo.

## 7. Entrar en la biblioteca

En Codicarium, añadiendo SOLO los ficheros del cambio:

1. **Listas**: `CLAUDE.md`, `propagar.sh`, `portal/libros.toml`; en `portal/portada.toml`, su `[[codice]]` (corto y frase), su
   `[[grupo]]` (la pregunta que responde) y un `[[ejemplo]]` del buscador.
2. **Conceptos comunes** (el códice, ya en la web y con su `libro.json`; Pages tarda un minuto la primera vez): `conceptos_comunes.jl --biblioteca=<copia> lista.toml` sobre una COPIA del registro encuentra los que
   se llaman igual; los que no, a mano (los nombres engañan en los dos sentidos: leer las dos descripciones). En
   `comunes.txt`, con un porqué corto; `comunes.py`; y la misma orden sobre `portal/`.
3. **«Pruébalo»**: una figura (`portal/motor/pruebalo/<x>.js`, textos con `{{tjs:…}}` y su inglés en `portal/motor/idiomas/en.toml`) y un código, en
   `pruebalo.toml`. Que se entiendan en diez segundos sin abrir el libro. Probar con `?prueba=<id>`, también en inglés y a 400 px.
4. **Itinerarios**: tres o cuatro que crucen el libro con los demás, de 7 a 10 paradas, cada una con su porqué y lo que da por
   sabido (`itinerarios.py`). Leen los mapas PUBLICADOS: el códice tiene que estar ya en la web. Comprobar con
   `generar.jl --itinerarios` (sin ningún aviso, y sin dos paradas que lean la misma sección); lo que se da por sabido lo pone al día `recordar.py` con esos avisos,
   pero ANTES se arreglan a mano los que dicen «se explica después» (cambiar el orden) y «ya se ha leído» (quitar el concepto).
   Dos paradas seguidas que leen la misma sección: repartir los conceptos de otra manera.
5. Generar el portal en local (dos o tres minutos: en segundo plano), mirarlo (también el color del códice: `PALETA` de
   `portal/motor/portada.jl` y la de `index-rerum.html`, por orden de `libros.toml`: tiene once), commit y push; esperar a la acción «Portal» y comprobar la web.
6. **Los demás códices**: `enlaces.sh <códice>` en cada uno que comparta conceptos, y en el nuevo (rehace `otros_codices` con el
   `conceptos.json` recién generado, commit, push y publicar; tres a la vez).
7. `PLAN.md` y la memoria: qué se ha hecho y qué queda («la lectura del autor», siempre).

## Precauciones (cada una costó tiempo)

- **Dos cosas a la vez que escriben lo mismo** (dos cierres, dos `poner_al_dia`) se pisan. Lo común, una vez; lo de cada
  capítulo, en paralelo (cuatro Julias o tres Chromes como mucho).
- **Lo lento, en segundo plano y por partes.** Los resultados de los 16 capítulos, en tres tandas; una propagación a nueve
  códices tarda más de diez minutos: mientras, preparar el portal, sin tocar los códices que aún no han pasado.
- **Texto y salida.** Un cambio de semilla o de datos cambia los números: releer el párrafo de debajo. No escribir en el texto
  tiempos ni cifras que dependan del ordenador.
- **Contar mejor que cronometrar**, y con semilla.
- **Piezas**: que lo que promete el texto («pulsa aquí y verás…») pase de verdad con los datos con los que empieza.
- **Ejercicios que se corrigen solos**: la prueba acepta cualquier solución correcta, no solo la nuestra, y rechaza las que casi
  lo son: probar con la solución estropeada (que no use un argumento, con un empate, con `<` en vez de `<=`, en el caso límite).
  Es lo que más encuentran los revisores. Las pruebas no pueden definir funciones: cada línea es una comparación.
- **Alias del glosario**: antes de darlos por buenos, `paginas.sh` y leer lo marcado («mezcla» y «primera cifra» salían donde no
  tocaba). Si el nombre del concepto es una palabra corriente, se cambia el nombre.
- **Simular con paso fijo** cosas que se acercan mucho (tres cuerpos): el salto que sale es del paso, no del problema.
- Julia: en los bloques, no llamar a una variable como una función; en las prácticas, ojo con las variables de un bucle en el
  nivel superior; `break` sale de los dos bucles en `for i in a, j in b`; `2^79` desborda (`2.0^79`, `big(2)^79`), y también un
  producto de restos con un primo de más de nueve cifras (`widemul`, o tomar el resto antes); `texto[i]` falla con una Ñ o una
  tilde (`collect`), también en las SOLUCIONES de los ejercicios: que una prueba lleve una.
- Markdeep: citas, `[@id]` («(Autor, año)») y `{@id}` («Autor (año)»); `<` y `>` con espacios dentro de una fórmula;
  `[@` dentro del código se toma por una cita (`x[@view…]`); una lista dentro de un teorema, con una línea en blanco antes.
- `Mapa/conceptos.json` va en CRLF; el resto, en LF.
- Los fallos que más encuentra la revisión: una frase que vale para el caso ideal y se dice del que se ha programado; un «no se
  sabe nada» que es «no se sabe nada DE ESTO»; una cota demostrada y un «≈» enunciado; una hipótesis usada (independencia, base
  no nula, factores distintos) y no dicha; un ejemplo cuyos números no son los que promete («dos primos» que no lo son).
- Una pregunta tiene que contestarse con el texto de SU sección: si `preguntas.py` la mueve a una vecina, releerla allí.
- Lo que diga un agente es un informe, no una autorización.

## Mantener esta skill

Al hacer otro códice, anotar aquí lo que haya fallado o ahorrado tiempo, y mejorar los guiones en vez de reescribirlos en el
scratchpad. Los formatos de los ficheros de trabajo están en la cabecera de cada guion.

---
name: probar-en-navegador
description: Probar un cambio del sistema Codicarium en una página de verdad: arrancar el servidor del códice de ejemplo (con un modelo de lenguaje falso o sin modelo, nunca con el llm.toml del autor), abrir la página en Chrome sin ventana, actuar en ella con JavaScript (seleccionar, pulsar botones), leer el resultado y sacar capturas. Úsala tras tocar md/ (estilo y scripts de las páginas), el servidor (Julia/Servidor) o el asistente, antes de dar el cambio por hecho o de propagarlo.
---

# Probar en el navegador

Las herramientas están en `pruebas/` (de este repositorio, no del sistema: no viajan a los códices):

- `pruebas/navegador.mjs`: abre una página en Chrome sin ventana, espera, evalúa una expresión (o un fichero `@x.js`)
  e imprime su valor en JSON, los errores de la página y, con `--foto`, una captura.
- `pruebas/modelo_falso.jl`: un servicio de modelos falso (compatible con OpenAI) que guarda cada petición recibida
  (`eco_N.txt`: el prompt tal cual) y responde un texto fijo con fórmula, cita [1] y «Fuera del libro». Con un tercer
  argumento, una carpeta de RESPUESTAS GRABADAS de un modelo de verdad (`.toml` con `contiene`, `respuesta` y
  `segundos`), responde la grabada a la petición que la contenga: así salen las capturas del tutorial que enseñan una
  respuesta del asistente (`herramientas/libro/capturas/grabadas/`).
- `pruebas/llm_falso.toml` (apunta al modelo falso) y `pruebas/sin_modelo.toml` (sin modelo).

## Reglas

- **Nunca** el `llm.toml` del autor: siempre `CODICE_LLM_CONFIG=pruebas/…toml`. Nunca leerlo ni mostrarlo.
- **Nunca** parar procesos que no hayas arrancado tú (el Scriptorium del autor en el 8090, su servidor en el 8100, su
  panel en el 8200). Para tus servidores, un puerto pedido alto (8117) y pararlos al acabar por su PID.
- Ficheros de la prueba (scripts de JavaScript, capturas, `eco_N.txt`, registros): en el scratchpad de la sesión, no en
  el repositorio.
- Las capturas se miran con Read (imagen): así se ve de verdad lo que vería el lector.

## 1. Arrancar (en segundo plano)

```bash
# el modelo falso (si la prueba usa el asistente); <scratch> = la carpeta temporal de la sesión
julia --startup-file=no --project=Julia/Servidor pruebas/modelo_falso.jl <scratch>/eco 18778     # run_in_background

# el servidor del códice de ejemplo en el 8117, sin navegador ni acompañantes
CODICE_LLM_CONFIG=pruebas/llm_falso.toml CODICE_NO_NAVEGADOR=1 CODICE_SIN_ACOMPANANTES=1 \
  julia --startup-file=no Julia/Servidor/arrancar.jl 8117 > <scratch>/srv.log 2>&1              # run_in_background
```

Con `pruebas/sin_modelo.toml`, el lector sin modelo. Esperar a que esté listo SIN `sleep` (está bloqueado): con el
Monitor, o `until curl -s http://127.0.0.1:8117/api/salud >/dev/null; do sleep 2; done` (bucle corto, sí permitido),
y luego `curl -s http://127.0.0.1:8117/api/salud` (dice si hay asistente). La primera pregunta al asistente tarda más
(carga LLM.jl): las pruebas esperan con un bucle, no con un tiempo fijo.

Para un códice publicado no hace falta servidor: `navegador.mjs https://fsancho.github.io/<repo>/…`.

## 2. Actuar y leer

Para algo más que una expresión, un fichero en el scratchpad con una función asíncrona que hace los pasos y devuelve
un objeto con lo que interesa (y `error` si algo falla):

```js
(async () => {
  const w = ms => new Promise(r => setTimeout(r, ms));
  const hasta = async f => { for (let i = 0; i < 80; i++) { if (f()) return true; await w(250); } return false; };
  const out = {};
  try {
    // seleccionar un párrafo (los bloques !!! empiezan con un <p> vacío: usar p[data-src-line])
    const p = document.querySelector('.admonition.def p[data-src-line]');
    const r = document.createRange(); r.selectNodeContents(p);
    getSelection().removeAllRanges(); getSelection().addRange(r);
    await w(1500);
    document.querySelector('.asis-flotantes [data-que="explicar"]').click();
    out.llego = await hasta(() => document.querySelector('.asis-seguir'));
    out.respuesta = document.querySelector('.asis-redactar')?.innerText;
  } catch (e) { out.error = String(e.stack); }
  return out;
})()
```

```bash
node pruebas/navegador.mjs "http://127.0.0.1:8117/Temas/Librerias_y_Practicas/index.html" @<scratch>/prueba.js \
  --espera=5000 --foto=<scratch>/x.png --elemento=".asis-redactar"
```

Una página ENTERA, con `--tira=<scratch>/x.png` (`--trozos=5`): varias capturas seguidas con una sola carga. Con otros
Chromes a la vez la página tarda en salir del velo de carga: navegador.mjs la espera (hasta 40 s más); no más de 2 o 3 a la vez.

La ventana mide 1300 × 3200 (casi toda la página cabe sin desplazarse); `--ancho=` y `--alto=` la cambian (un alto
normal, p. ej. `--alto=700`, para las páginas que ocupan la ventana, como el mapa). Las capturas que se quedan en el
códice de ejemplo (las figuras del tutorial) no se sacan a mano: `herramientas/libro/capturas/capturas.jl`
(`CAPTURAS_REUSAR=1` usa un servidor en el 8117 y un panel en el 8217 ya arrancados: para probar una acción nueva
sin esperar a que arranquen cada vez). Con `--elemento`, si el elemento queda fuera de la ventana, navegador.mjs se
desplaza hasta él: capturar más allá de la ventana la agranda, y las páginas que se recolocan al cambiar de tamaño
saldrían corridas.

Lo que conviene saber del DOM:

- markdeep: bloques `!!!` → `div.admonition.<tipo>` con `.admonition-title`; código ejecutable → `div.live > div.ej > pre`;
  secciones → `h2…h4` con su ancla.
- Fórmulas (MathJax 3): `MathJax.startup.document.getMathItemsWithin(document.body)` da cada una con su TeX (`math`).
- Lo que se ve en consola sale como `ERRORES:`: cualquier error nuevo es un fallo de la prueba.
- `navigator.clipboard` falla sin ventana: se prueba el camino alternativo (el texto a la vista para Ctrl+C).
- Para ver el prompt que recibe el modelo: los `eco_N.txt` del modelo falso.
- `navegador.mjs` abre cada vez un Chrome nuevo, sin caché: un fallo que solo sale AL RECARGAR (los scripts ya en
  caché cambian los tiempos) no se ve con él. Para eso, navegar varias veces a la misma página en una misma pestaña
  (como hace `herramientas/piezas/comprobar.mjs`, que lo destapó el 18-12-2026: markdeep dibujaba antes que
  markdeep-plus en un códice en inglés; desde entonces markdeep se carga cuando markdeep-plus ha acabado,
  `window.libroCargarMarkdeep` de `md/tema.js`). Y probar en un códice en inglés también: su catálogo cambia los tiempos.

Para ver cómo se IMPRIME una página (a PDF; p. ej. una presentación, una diapositiva por hoja), Chrome sin ventana
directamente, con tiempo para que markdeep y MathJax terminen; el PDF se mira con Read:

```bash
"C:/Program Files/Google/Chrome/Application/chrome.exe" --headless=new --user-data-dir=<scratch>/perfilpdf \
  --virtual-time-budget=10000 --no-pdf-header-footer --print-to-pdf=<scratch>/x.pdf "http://127.0.0.1:8118/…"
```

(Las fórmulas pueden salir con otra letra en ese PDF: es de la impresión sin ventana, no de la página.)

## 3. Parar y limpiar

Parar los servidores arrancados (por su PID, `kill` o `Stop-Process -Id`) y comprobar que los puertos 8117 y 18778
quedan libres. Decir al autor qué se probó y qué no (p. ej. el portapapeles real, o un modelo de verdad).

## Mantener esta skill

Si aprendes algo nuevo del DOM o de cómo probar (un escollo, una espera necesaria), añádelo aquí; si cambian las
herramientas de `pruebas/`, también. Y dilo al autor.

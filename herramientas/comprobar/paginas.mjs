// paginas.mjs — abre las páginas del códice en Chrome sin ventana y busca lo que solo se ve DIBUJADO: lo que markdeep,
// markdeep-plus, MathJax y los scripts del sistema no han sabido hacer. Se pensó para repasar un libro recién importado
// de LaTeX, pero vale para cualquier códice tras un cambio grande. No corrige nada: es una lista para revisar a mano.
//
// Uso: node paginas.mjs <raíz del códice> <página> [<página> ...]      (rutas de las páginas desde la raíz)
//      (lo normal es llamarla desde paginas.jl, que elige las páginas)
//
// Por cada página, avisa de:
//   - IMÁGENES que no cargan (también las que el navegador cargaría al bajar: se fuerzan todas);
//   - REFERENCIAS sin resolver: «??etiqueta» de markdeep-plus ([[#x]] a una etiqueta que no existe) y citas a una
//     referencia que no está en el registro (referencias.js);
//   - ENLACES rotos: a un ancla que no existe en la página, a otra página del códice que no existe, o a un ancla que no
//     existe en otra página revisada en la misma ejecución;
//   - FÓRMULAS que MathJax no entiende;
//   - MARCADO sin convertir en el texto visible (fuera del código): «!!!tipo», órdenes de LaTeX (\ref, \cite, \begin…),
//     «[[#», «^[», vallas «~~~»;
//   - ERRORES de la consola y excepciones de JavaScript (sin los intentos de servidor.js de encontrar el servidor).
// Sale con 1 si hay algún aviso, 0 si no, 2 si no puede comprobar (sin Chrome).
import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { existsSync, rmSync } from 'node:fs';
import { pathToFileURL, fileURLToPath } from 'node:url';
import { join, resolve } from 'node:path';

const [raiz, ...paginas] = process.argv.slice(2);
if (!raiz || !paginas.length) { console.error('Uso: node paginas.mjs <raíz del códice> <página>...'); process.exit(2); }

const candidatos = [process.env.CHROME,
  'C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome', '/usr/bin/chromium'];
const navegador = candidatos.find(c => c && existsSync(c));
if (!navegador) { console.error('No encuentro Chrome: indica su ruta en la variable CHROME'); process.exit(2); }

// (un puerto libre y un perfil propio en cada ejecución: si una anterior dejó su Chrome abierto, no se mezclan)
const PUERTO = await new Promise(r => { const s = createServer().listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => r(p)); }); });
const perfil = join(process.env.TEMP || process.env.TMPDIR || '/tmp', 'libro-paginas-' + process.pid);
const chrome = spawn(navegador, ['--headless=new', `--remote-debugging-port=${PUERTO}`, '--allow-file-access-from-files',
  '--window-size=1400,1000', '--user-data-dir=' + perfil, 'about:blank']);
const cerrar = codigo => { try { chrome.kill(); } catch { } try { rmSync(perfil, { recursive: true, force: true }); } catch { } process.exit(codigo); };
const espera = ms => new Promise(r => setTimeout(r, ms));
let tabs = null;
for (let i = 0; i < 120 && !tabs; i++) {            // (hasta 30 s: con el ordenador ocupado, Chrome tarda en arrancar)
  await espera(250);
  try { tabs = await (await fetch(`http://127.0.0.1:${PUERTO}/json`)).json(); } catch { }
}
if (!tabs || !tabs.some(t => t.type === 'page')) { console.error(`Chrome (${navegador}) no ha respondido en 30 s.`); cerrar(2); }
const ws = new WebSocket(tabs.find(t => t.type === 'page').webSocketDebuggerUrl);
await new Promise(r => ws.onopen = r);
let id = 0; const pend = {};
let consola = [];                                    // los mensajes de la página que se está revisando
// servidor.js busca el servidor del códice probando puertos: esos fallos son normales sin servidor
// (y los servidores ACOMPAÑANTES, que buscan el suyo igual: cualquier conexión rechazada en esta máquina;
// y los ficheros OPCIONALES de cada capítulo: sus preguntas de autoevaluación y las salidas guardadas, que un capítulo
// sin preguntas o sin bloques ejecutables no tiene)
// (los avisos de markdeep-plus y referencias.js por una etiqueta o una cita desconocidas ya salen como «referencia» y «cita»)
const ES_SONDEO = t => /etiqueta desconocida|referencia desconocida|ERR_CONNECTION_REFUSED.*(127\.0\.0\.1|localhost)|(127\.0\.0\.1|localhost):\d+\/|index\.(preguntas|salidas)\.js|herramientas\/asistente\/preguntas\//.test(t || '');
ws.onmessage = e => {
  const m = JSON.parse(e.data);
  if (m.id && pend[m.id]) { pend[m.id](m.result || {}); delete pend[m.id]; return; }
  if (m.method === 'Runtime.consoleAPICalled' && (m.params.type === 'error' || m.params.type === 'warning')) {
    const texto = m.params.args.map(a => a.value ?? a.description ?? '').join(' ');
    if (!ES_SONDEO(texto)) consola.push((m.params.type === 'error' ? 'error: ' : 'aviso: ') + texto);
  } else if (m.method === 'Runtime.exceptionThrown') {
    const d = m.params.exceptionDetails;
    consola.push('excepción: ' + ((d.exception && d.exception.description) || d.text).split('\n')[0]);
  } else if (m.method === 'Log.entryAdded' && m.params.entry.level === 'error') {
    const en = m.params.entry;
    // (las imágenes que fallan ya salen como «imagen», con su ruta tal como está en la página)
    const esImagen = /\.(png|jpe?g|gif|svg|webp)(\?|#|$)/i.test(en.url || '');
    if (!esImagen && !ES_SONDEO(en.url) && !ES_SONDEO(en.text)) consola.push('error: ' + en.text + (en.url ? ' (' + en.url + ')' : ''));
  }
};
const cmd = (method, params = {}) => new Promise(r => { pend[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
let ultimoError = '';
const ev = async (e, awaitPromise = false) => {
  const r = await cmd('Runtime.evaluate', { expression: e, returnByValue: true, awaitPromise });
  const d = r.exceptionDetails;
  ultimoError = d ? ((d.exception && d.exception.description) || d.text || '').split('\n')[0] : '';
  return (r.result || {}).value;
};
await cmd('Runtime.enable'); await cmd('Log.enable'); await cmd('Page.enable');
await cmd('Emulation.setEmulatedMedia', { features: [{ name: 'prefers-reduced-motion', value: 'reduce' }] });

// Lo que se mira en la página ya dibujada (devuelve los avisos y sus anclas, para los enlaces entre páginas)
const REVISAR = `(async () => {
  const visibles = s => [...document.querySelectorAll(s)];
  const corto = t => (t || '').replace(/\\s+/g, ' ').trim().slice(0, 90);
  // imágenes: se fuerzan todas (las «lazy» no cargarían sin bajar) y se espera a que terminen
  const imgs = visibles('img');
  imgs.forEach(i => { i.loading = 'eager'; });
  await Promise.race([Promise.all(imgs.map(i => i.complete ? 0 : new Promise(r => { i.onload = i.onerror = r; }))),
                      new Promise(r => setTimeout(r, 15000))]);
  const avisos = [];
  for (const i of imgs) if (!i.complete || i.naturalWidth === 0) avisos.push(['imagen', i.getAttribute('src')]);
  for (const s of visibles('.mdplus-error')) avisos.push(['referencia', corto(s.textContent)]);
  for (const s of visibles('.cita-error')) avisos.push(['cita', corto(s.textContent)]);
  // MathJax 3: un error de sintaxis es mjx-merror; una orden que no conoce queda como texto en rojo; un ref o un eqref
  // a una etiqueta que no existe, «???»
  for (const m of visibles('mjx-merror, .MathJax_Error, [data-mjx-error]'))
    avisos.push(['fórmula', corto(m.getAttribute('data-mjx-error') || m.getAttribute('title') || m.textContent)]);
  for (const m of visibles('mjx-mtext[style*="red"]')) {
    // (MathJax no escribe las letras: cada una es un mjx-c con su código en la clase, mjx-c5C = «\\»)
    const letras = [...m.querySelectorAll('mjx-c')].map(c => {
      const k = /mjx-c([0-9A-F]+)/.exec(c.className);
      return k ? String.fromCodePoint(parseInt(k[1], 16)) : '';
    }).join('');
    avisos.push(['fórmula', 'orden desconocida (en rojo): ' + corto(letras || m.textContent)]);
  }
  for (const m of visibles('.MathJax_ref')) if (m.textContent.includes('???'))
    avisos.push(['referencia', 'un ref o un eqref de LaTeX sin resolver (MathJax escribe «???»)']);
  // enlaces: los de la misma página se comprueban aquí; los de otras, en Node (que sabe qué ficheros hay)
  const anclas = new Set([...visibles('[id]')].map(e => e.id).concat([...visibles('a[name]')].map(a => a.getAttribute('name'))));
  const fuera = [];
  for (const a of visibles('a[href]')) {
    const h = a.getAttribute('href');
    if (!h || /^(https?:|mailto:|javascript:|data:)/i.test(h)) continue;
    if (a.querySelector('img') && /\\.(png|jpe?g|gif|svg|webp)$/i.test(h)) continue;   // (la imagen, ya revisada)
    if (h.startsWith('#')) {
      const n = decodeURIComponent(h.slice(1));
      if (n && !anclas.has(n) && !anclas.has(h.slice(1))) avisos.push(['enlace', h + ' («' + corto(a.textContent) + '»)']);
    } else fuera.push([a.href, corto(a.textContent)]);
  }
  // marcado sin convertir, en el texto visible fuera del código, las fórmulas y los scripts
  const FUERA = 'pre, code, script, style, textarea, mjx-container, .MathJax, svg, .incrustado';
  // (órdenes de LaTeX: cualquier barra invertida seguida de una palabra, y las barras con paréntesis o corchetes, o los
  // dos dólares, de una fórmula que MathJax no ha podido leer)
  const MARCAS = /!!!\\w|\\\\[a-zA-Z]{2,}|\\\\[()\\[\\]]|\\$\\$|\\[\\[#|\\^\\[|~~~/;
  const caminante = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
  const vistos = new Set();
  for (let n; (n = caminante.nextNode());) {
    const p = n.parentElement;
    if (!p || p.closest(FUERA) || !p.getClientRects().length) continue;      // (fuera del código, y a la vista)
    const m = n.nodeValue.match(MARCAS);
    if (m && !vistos.has(p)) {
      vistos.add(p);
      const i = n.nodeValue.indexOf(m[0]);
      avisos.push(['marcado', corto(n.nodeValue.slice(Math.max(0, i - 30), i + 60))]);
    }
  }
  return {avisos, anclas: [...anclas], fuera};
})()`;

// espera a que la página termine de dibujarse: el cuerpo deja de cambiar (y MathJax, si lo hay, termina); máx. 40 s
const ESTADO = `(() => { const md = document.querySelector('.md'); return md ? document.body.innerHTML.length : -1; })()`;
// (si la página tiene fórmulas, window.MathJax es primero solo la configuración, mientras se descarga: se espera a que
// arranque y a que termine su primer dibujo, startup.promise)
const MATHJAX = `new Promise(ok => { const t = Date.now(); (function esperar() {
  if (window.MathJax && MathJax.startup && MathJax.startup.promise) MathJax.startup.promise.then(() => ok(1), () => ok(0));
  else if (!window.MathJax || Date.now() - t > 30000) ok(0);
  else setTimeout(esperar, 100);
})(); })`;

async function quieta() {                // el cuerpo no cambia en 1 s (máx. 40 s)
  let anterior = -2, estable = 0;
  for (let t = 0; t < 160 && estable < 4; t++) {
    await espera(250);
    const n = await ev(ESTADO);
    estable = (n > 0 && n === anterior) ? estable + 1 : 0;
    anterior = n;
  }
  return estable >= 4;
}

const resultados = [];
const anclasDe = new Map();              // fichero → Set de anclas (de las páginas revisadas)
for (const p of paginas) {
  const fichero = resolve(raiz, p);
  consola = [];
  await cmd('Page.navigate', { url: pathToFileURL(fichero).href });
  if (!(await quieta())) consola.push('la página no ha terminado de dibujarse en 40 s');
  await Promise.race([ev(MATHJAX, true), espera(35000)]);
  await quieta();                        // (MathJax carga algunas extensiones después y vuelve a dibujar esas fórmulas)
  let r = (await ev(REVISAR, true)) || { avisos: [['página', 'no se ha podido revisar: ' + ultimoError]], anclas: [], fuera: [] };
  if (r.avisos.some(([tipo]) => tipo === 'fórmula')) {     // un aviso de fórmula se confirma con una segunda mirada
    await espera(3000); await quieta();
    r = (await ev(REVISAR, true)) || r;
  }
  anclasDe.set(fichero.toLowerCase(), new Set(r.anclas));
  resultados.push({ pagina: p, fichero, ...r, consola: [...new Set(consola)] });
}

// enlaces a otras páginas: el fichero existe; y, si se ha revisado, también su ancla
for (const r of resultados) {
  for (const [href, texto] of r.fuera) {
    if (!href.startsWith('file:')) continue;
    const [base, ancla] = href.split('#');
    let destino;
    try { destino = fileURLToPath(base); } catch { continue; }
    if (!existsSync(destino)) { r.avisos.push(['enlace', `${decodeURIComponent(base.split('/').slice(-2).join('/'))} no existe («${texto}»)`]); continue; }
    const suyas = anclasDe.get(destino.toLowerCase());
    if (ancla && suyas && !suyas.has(ancla) && !suyas.has(decodeURIComponent(ancla)))
      r.avisos.push(['enlace', `${decodeURIComponent(base.split('/').slice(-2).join('/'))}#${ancla} («${texto}»): esa ancla no existe`]);
  }
}

let total = 0;
for (const r of resultados) {
  const n = r.avisos.length + r.consola.length;
  total += n;
  console.log(`${n ? '✗' : '✓'} ${r.pagina}${n ? `: ${n} aviso${n > 1 ? 's' : ''}` : ''}`);
  for (const [tipo, texto] of r.avisos) console.log(`    ${tipo}: ${texto}`);
  for (const c of r.consola) console.log(`    consola, ${c}`);
}
console.log(`\n${resultados.length} página${resultados.length > 1 ? 's' : ''} revisada${resultados.length > 1 ? 's' : ''}, ` +
  (total ? `${total} aviso${total > 1 ? 's' : ''} para mirar a mano.` : 'sin avisos.'));
cerrar(total ? 1 : 0);

// Saca los encabezados de sección de páginas markdeep, con el id de su ancla, abriéndolas en Chrome sin ventana.
// Las anclas las calcula markdeep al dibujar la página (minúsculas, "_" por espacios, quita algunas palabras...),
// así que la forma fiable de conocerlas es preguntárselas al navegador.
//
// Uso: node anclas.mjs <carpeta de las páginas> <salida.json> <página> [<página> ...]
// Salida: { "<página>": [ {nivel, texto, ancla}, ... ], ... }
import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { writeFileSync, existsSync, rmSync } from 'node:fs';
import { pathToFileURL } from 'node:url';
import { join } from 'node:path';

const [carpeta, salida, ...paginas] = process.argv.slice(2);
if (!carpeta || !salida || !paginas.length) {
  console.error('Uso: node anclas.mjs <carpeta> <salida.json> <página>...'); process.exit(2);
}
const candidatos = [process.env.CHROME,
  'C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome', '/usr/bin/chromium'];
const navegador = candidatos.find(c => c && existsSync(c));
if (!navegador) { console.error('No encuentro Chrome: indica su ruta en la variable CHROME'); process.exit(2); }

// (un puerto libre, nunca uno fijo: dos a la vez, p. ej. en los paneles de dos códices, hablarían con el mismo Chrome)
const PUERTO = await new Promise(r => { const s = createServer().listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => r(p)); }); });
// (un perfil propio en cada ejecución: si una anterior dejó su Chrome abierto con el mismo perfil, el nuevo se le uniría y
// no abriría el puerto de depuración)
const perfil = join(process.env.TEMP || process.env.TMPDIR || '/tmp', 'libro-anclas-' + process.pid);
const chrome = spawn(navegador, ['--headless=new', `--remote-debugging-port=${PUERTO}`, '--allow-file-access-from-files',
  '--user-data-dir=' + perfil, 'about:blank']);
const cerrar = codigo => { try { chrome.kill(); } catch { } try { rmSync(perfil, { recursive: true, force: true }); } catch { } process.exit(codigo); };
const espera = ms => new Promise(r => setTimeout(r, ms));
let tabs = null;
for (let i = 0; i < 120 && !tabs; i++) {            // (hasta 30 s: con el ordenador ocupado, Chrome tarda en arrancar)
  await espera(250);
  try { tabs = await (await fetch(`http://127.0.0.1:${PUERTO}/json`)).json(); } catch { }
}
if (!tabs || !tabs.some(t => t.type === 'page')) {
  console.error(`Chrome (${navegador}) no ha respondido en 30 s en el puerto ${PUERTO}.`); cerrar(1);
}
const ws = new WebSocket(tabs.find(t => t.type === 'page').webSocketDebuggerUrl);
await new Promise(r => ws.onopen = r);
let id = 0; const pend = {};
ws.onmessage = e => { const m = JSON.parse(e.data); if (pend[m.id]) { pend[m.id](m.result); delete pend[m.id]; } };
const cmd = (method, params = {}) => new Promise(r => { pend[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
const ev = async e => (await cmd('Runtime.evaluate', { expression: e, returnByValue: true })).result.value;

const LEER = `[...document.querySelectorAll('.md h1, .md h2, .md h3, .md h4')].map(h => {
    const a = h.previousElementSibling && h.previousElementSibling.matches('a.target') ? h.previousElementSibling : h.querySelector('a[name]');
    return {nivel: +h.tagName[1], texto: h.textContent.replace(/^[0-9.]+\\s*/, '').trim(), ancla: a ? (a.getAttribute('name') || a.id) : (h.id || null)};
})`;
const resultado = {};
for (const p of paginas) {
  await cmd('Page.navigate', { url: pathToFileURL(join(carpeta, p)).href });
  // Espera a que markdeep termine: la lista de encabezados deja de cambiar (máximo 20 s)
  let anterior = '', estable = 0, lista = [];
  for (let t = 0; t < 80 && estable < 3; t++) {
    await espera(250);
    lista = (await ev(LEER)) || [];
    const firma = JSON.stringify(lista);
    estable = (lista.length && firma === anterior) ? estable + 1 : 0;
    anterior = firma;
  }
  resultado[p] = lista;
  console.log(`  ${p}: ${lista.length} encabezados`);
}
writeFileSync(salida, JSON.stringify(resultado, null, 1));
cerrar(0);

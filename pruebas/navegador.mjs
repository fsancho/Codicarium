// navegador.mjs — abre una página en Chrome SIN VENTANA, evalúa JavaScript en ella y, si se pide, saca una captura.
//
//   node pruebas/navegador.mjs <url> <expresión | @fichero.js> [opciones]
//
//   --espera=ms        cuánto esperar tras cargar antes de evaluar (4000; markdeep y MathJax tardan)
//   --foto=x.png       captura de la página (o de --elemento) en ese fichero
//   --tira=x           la página entera en trozos, con una sola carga: x_0.png, x_1.png… (--trozos=5)
//   --elemento=css     el elemento que se captura (si no, la ventana entera)
//   --ancho=px         ancho de la ventana (1300)
//   --alto=px          alto de la ventana (3200: casi toda la página cabe; menos, para las páginas que ocupan la ventana)
//
// La expresión puede ser asíncrona (se espera su promesa) y su valor se imprime como JSON. Al final, los errores de
// JavaScript de la página (ERRORES: …) y los mensajes de consola de tipo error. Sin dependencias: Node 22+ (fetch y
// WebSocket propios) y Chrome o Edge instalados (o la variable CHROME con su ruta).
//
// Ojo: en Chrome sin ventana, navigator.clipboard falla (no hay foco ni permiso): se prueba el camino alternativo.
import { spawn } from 'node:child_process';
import { mkdtempSync, readFileSync, writeFileSync, existsSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createServer } from 'node:net';

const [, , URL_, EXPR_, ...resto] = process.argv;
if (!URL_ || !EXPR_) { console.error('uso: node pruebas/navegador.mjs <url> <expresión | @fichero.js> [--espera=ms] [--foto=x.png] [--elemento=css] [--ancho=px] [--alto=px]'); process.exit(2); }
const op = Object.fromEntries(resto.map(a => a.replace(/^--/, '').split(/=(.*)/s).slice(0, 2)));
const EXPR = EXPR_.startsWith('@') ? readFileSync(EXPR_.slice(1), 'utf8') : EXPR_;

const candidatos = [process.env.CHROME,
  'C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome', '/usr/bin/chromium'];
const CHROME = candidatos.find(c => c && existsSync(c));
if (!CHROME) { console.error('No encuentro Chrome: pon su ruta en la variable CHROME'); process.exit(2); }

// un puerto libre para la depuración remota (nunca uno fijo: podría estar ocupado)
const puerto = await new Promise(r => { const s = createServer().listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => r(p)); }); });
const perfil = mkdtempSync(join(tmpdir(), 'navegador-'));
const chrome = spawn(CHROME, ['--headless=new', `--remote-debugging-port=${puerto}`, `--user-data-dir=${perfil}`,
  `--window-size=${op.ancho || 1300},${op.alto || 3200}`, '--no-first-run', '--no-default-browser-check', 'about:blank'], { stdio: 'ignore' });
const espera = ms => new Promise(r => setTimeout(r, ms));
const acabar = code => { try { chrome.kill(); } catch {} setTimeout(() => { try { rmSync(perfil, { recursive: true, force: true }); } catch {} process.exit(code); }, 300); };

let lista; for (let i = 0; i < 80 && !lista; i++) { try { lista = await (await fetch(`http://127.0.0.1:${puerto}/json`)).json(); } catch { await espera(250); } }
if (!lista) { console.error('Chrome no arrancó'); acabar(1); }
const ws = new WebSocket(lista.find(t => t.type === 'page').webSocketDebuggerUrl);
await new Promise(r => ws.onopen = r);
let n = 0; const pend = {}; const errores = [];
const cmd = (method, params = {}) => new Promise(r => { const id = ++n; pend[id] = r; ws.send(JSON.stringify({ id, method, params })); });
ws.onmessage = m => {
  const d = JSON.parse(m.data);
  if (d.id && pend[d.id]) { pend[d.id](d.result ?? { error: d.error }); delete pend[d.id]; }
  if (d.method === 'Runtime.exceptionThrown') errores.push(d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text);
  if (d.method === 'Runtime.consoleAPICalled' && d.params.type === 'error') errores.push('console.error: ' + d.params.args.map(a => a.value ?? a.description).join(' '));
};
await cmd('Runtime.enable'); await cmd('Page.enable');
await cmd('Page.navigate', { url: URL_ });
await espera(Number(op.espera || 4000));
// (con el ordenador ocupado la página puede seguir detrás del velo de carga: se la espera, hasta 40 s más)
for (let i = 0; i < 80; i++) {
  const q = await cmd('Runtime.evaluate', { returnByValue: true, expression: "document.readyState !== 'complete' || document.documentElement.classList.contains('libro-cargando')" });
  if (!q.result?.value) { if (i) await espera(1500); break; }
  await espera(500);
}

const r = await cmd('Runtime.evaluate', { expression: EXPR, returnByValue: true, awaitPromise: true });
if (r.exceptionDetails) console.log('EXCEPCIÓN:', r.exceptionDetails.exception?.description || r.exceptionDetails.text);
else console.log(JSON.stringify(r.result?.value, null, 1));

if (op.foto) {
  let clip;
  if (op.elemento) {
    // (si el elemento no cabe en lo que se ve de la ventana, se desplaza hasta él: capturar más allá de la ventana la
    // agranda, y las páginas que se recolocan al cambiar de tamaño —markdeep, las notas al margen— lo moverían)
    const z = (await cmd('Runtime.evaluate', { returnByValue: true, awaitPromise: true, expression:
      `(async () => { const e = document.querySelector(${JSON.stringify(op.elemento)}); if (!e) return null;
         let b = e.getBoundingClientRect();
         if (b.top < 0 || b.bottom > innerHeight) { scrollTo(0, Math.max(0, b.top + scrollY - 20)); await new Promise(r => setTimeout(r, 400)); b = e.getBoundingClientRect(); }
         return [b.x, b.y + scrollY, b.width, b.height, b.bottom <= innerHeight + 10]; })()` })).result.value;
    if (!z) console.log('AVISO: no hay ningún', op.elemento, '(captura de la ventana)');
    else clip = { x: Math.max(0, z[0] - 10), y: Math.max(0, z[1] - 10), width: z[2] + 20, height: Math.min(z[3] + 20, 3000), scale: 1, cabe: z[4] };
  }
  const s = await cmd('Page.captureScreenshot', { format: 'png', captureBeyondViewport: !!clip && !clip.cabe, ...(clip ? { clip: {x: clip.x, y: clip.y, width: clip.width, height: clip.height, scale: 1} } : {}) });
  writeFileSync(op.foto, Buffer.from(s.data, 'base64'));
  console.log('captura:', op.foto);
}
// la página entera, a trozos y en una sola carga: --tira=x (x_0.png, x_1.png…)
if (op.tira) {
  const paso = Number(op.alto || 3200) - 100;
  for (let k = 0; k < Number(op.trozos || 5); k++) {
    await cmd('Runtime.evaluate', { awaitPromise: true, expression: `new Promise(r => { scrollTo(0, ${k * paso}); setTimeout(r, 900); })` });
    const s = await cmd('Page.captureScreenshot', { format: 'png' });
    writeFileSync(`${op.tira}_${k}.png`, Buffer.from(s.data, 'base64'));
  }
}
if (errores.length) console.log('ERRORES:', errores);
acabar(0);

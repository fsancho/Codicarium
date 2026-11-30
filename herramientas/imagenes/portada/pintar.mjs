// pintar.mjs — LA PORTADA DE UN LIBRO como un códice antiguo (portada.html, al lado), en PNG, con Chrome sin ventana.
//   node herramientas/imagenes/portada/pintar.mjs herramientas/imagenes/portada/portada.html img/portada.png "siglas=IA&l1=Inteligencia&l2=Artificial&l3=en%20Julia&autor=…&anio=Anno%20MMXXVI"
// Parámetros: siglas (la capitular), l1 y l2 (el título, en dos líneas), l3 (subtítulo, en cursiva), autor, anio. Necesita
// Chrome e internet (las letras son de Google Fonts, licencia OFL). Después: registrarla en img/creditos.json (propia, con
// estos parámetros en su nota) y ponerla en «Ficha en el portal» de la Configuración.
import { spawn } from 'node:child_process';
import { writeFileSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
const [, , HTML, PNG, PARAMS] = process.argv;
const CHROME = process.env.CHROME || (process.platform === 'win32' ? 'C:/Program Files/Google/Chrome/Application/chrome.exe' :
  process.platform === 'darwin' ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : 'google-chrome');
const chrome = spawn(CHROME,
  ['--headless=new', '--remote-debugging-port=9347', `--user-data-dir=${mkdtempSync(join(tmpdir(), 'portada-'))}`, '--window-size=900,1200', 'about:blank'], { stdio: 'ignore' });
const espera = ms => new Promise(r => setTimeout(r, ms));
let p; for (let i = 0; i < 60; i++) { try { p = await (await fetch('http://127.0.0.1:9347/json')).json(); break; } catch { await espera(250); } }
const ws = new WebSocket(p.find(t => t.type === 'page').webSocketDebuggerUrl); await new Promise(r => ws.onopen = r);
let n = 0; const pend = {};
const cmd = (method, params = {}) => new Promise(r => { const id = ++n; pend[id] = r; ws.send(JSON.stringify({ id, method, params })); });
ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id && pend[d.id]) { pend[d.id](d.result); delete pend[d.id]; } };
await cmd('Page.enable'); await cmd('Runtime.enable');
await cmd('Emulation.setDeviceMetricsOverride', { width: 900, height: 1200, deviceScaleFactor: 1, mobile: false });
await cmd('Page.navigate', { url: pathToFileURL(HTML).href + '?' + PARAMS }); await espera(1500);
const letras = await cmd('Runtime.evaluate', { expression: `document.fonts.ready.then(() => [...document.fonts].filter(f => f.status === 'loaded').map(f => f.family).join(', '))`, awaitPromise: true, returnByValue: true });
await espera(800);
console.log('letras cargadas:', letras.result.value);
const r = await cmd('Page.captureScreenshot', { format: 'png', clip: { x: 0, y: 0, width: 900, height: 1200, scale: 1 } });
writeFileSync(PNG, Buffer.from(r.data, 'base64'));
chrome.kill(); process.exit(0);

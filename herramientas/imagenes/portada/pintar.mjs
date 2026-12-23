// pintar.mjs — LA PORTADA DE UN LIBRO como un códice antiguo (portada.html, al lado), en PNG, con Chrome sin ventana.
//   node herramientas/imagenes/portada/pintar.mjs herramientas/imagenes/portada/portada.html <salida> "<parámetros>" [ancho]
//   p. ej. … img/portada.jpg "siglas=IA&l1=Inteligencia&l2=Artificial&l3=en%20Julia&autor=…&anio=Anno%20MMXXVI" 300
// Parámetros: siglas (la capitular), l1 y l2 (el título, en dos líneas), l3 (subtítulo, en cursiva), autor (un %0A la parte en dos líneas), anio. La
// salida, en PNG o, si acaba en .jpg, en JPEG; con `ancho`, reducida a ese ancho (la página es de 900×1200 px). Lo que
// se PUBLICA es la reducida (la ficha del portal la enseña a unos 100 px de ancho: 300 basta, también en pantallas de
// alta densidad); el original de 900×1200 se guarda en el libro sin publicar ([web] excluir). Necesita Chrome e internet
// (las letras son de Google Fonts, licencia OFL). Después: registrarla en img/creditos.json (propia, con estos
// parámetros en su nota) y ponerla en «Ficha en el portal» de la Configuración.
import { spawn } from 'node:child_process';
import { createServer } from 'node:net';
import { writeFileSync, mkdtempSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
const [, , HTML, PNG, PARAMS, ANCHO] = process.argv;
const ESCALA = ANCHO ? Number(ANCHO) / 900 : 1, JPEG = /\.jpe?g$/i.test(PNG);
const CHROME = process.env.CHROME || (process.platform === 'win32' ? 'C:/Program Files/Google/Chrome/Application/chrome.exe' :
  process.platform === 'darwin' ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : 'google-chrome');
// (un puerto libre, nunca uno fijo: dos a la vez, p. ej. en los paneles de dos códices, hablarían con el mismo Chrome)
const PUERTO = await new Promise(r => { const s = createServer().listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => r(p)); }); });
const chrome = spawn(CHROME,
  ['--headless=new', `--remote-debugging-port=${PUERTO}`, `--user-data-dir=${mkdtempSync(join(tmpdir(), 'portada-'))}`, '--window-size=900,1200', 'about:blank'], { stdio: 'ignore' });
const espera = ms => new Promise(r => setTimeout(r, ms));
let p; for (let i = 0; i < 60; i++) { try { p = await (await fetch(`http://127.0.0.1:${PUERTO}/json`)).json(); break; } catch { await espera(250); } }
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
const r = await cmd('Page.captureScreenshot', { format: JPEG ? 'jpeg' : 'png', ...(JPEG ? { quality: 85 } : {}),
                                                   clip: { x: 0, y: 0, width: 900, height: 1200, scale: ESCALA } });
writeFileSync(PNG, Buffer.from(r.data, 'base64'));
chrome.kill(); process.exit(0);

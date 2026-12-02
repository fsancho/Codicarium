// tikz.mjs — DIBUJOS TikZ A SVG, para el importador de LaTeX (latex.jl). Usa TikZJax (https://tikzjax.com: TeX
// compilado a WebAssembly, licencia LPPL/GPL) en Chrome sin ventana: no hace falta tener LaTeX instalado.
//   node herramientas/importar/tikz.mjs trabajos.json [--paralelo 4] [--limite 150]
// trabajos.json: [{codigo, salida, bibliotecas, preambulo}], con el código de cada tikzpicture, el .svg que se escribe,
// las bibliotecas de \usetikzlibrary (separadas por comas) y las líneas del preámbulo que el dibujo necesita
// (\definecolor…). Las letras de TeX que usa el dibujo van DENTRO del SVG (sin ellas, el navegador pondría otras).
// Varios dibujos a la vez (--paralelo, pestañas de Chrome), cada uno con un límite de segundos (--limite): TeX en el
// navegador es lento con los dibujos de miles de coordenadas, y el que no acaba a tiempo se deja (se cierra su pestaña).
// Por cada dibujo escribe una línea, «✓ salida» o «✗ salida», al acabarlo. Necesita Node 22+, Chrome e internet. Los
// que fallan (TikZJax no tiene pgfplots ni todas las bibliotecas) no escriben nada: latex.jl lo avisa y deja su código.
import { spawn } from 'node:child_process';
import { readFileSync, writeFileSync, mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';

const args = process.argv.slice(2);
const opcion = (n, d) => { const i = args.indexOf(n); return i >= 0 ? Number(args[i + 1]) : d; };
const trabajos = JSON.parse(readFileSync(args[0], 'utf8'));
const PARALELO = Math.max(1, Math.min(opcion('--paralelo', 4), trabajos.length || 1));
const LIMITE = opcion('--limite', 150) * 1000;
const CHROME = process.env.CHROME || (process.platform === 'win32' ? 'C:/Program Files/Google/Chrome/Application/chrome.exe' :
  process.platform === 'darwin' ? '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome' : 'google-chrome');
const PUERTO = 9361 + Math.floor(Math.random() * 200);
const tmp = mkdtempSync(join(tmpdir(), 'tikz-'));
const chrome = spawn(CHROME, ['--headless=new', `--remote-debugging-port=${PUERTO}`, `--user-data-dir=${join(tmp, 'perfil')}`, 'about:blank'], { stdio: 'ignore' });
const espera = ms => new Promise(r => setTimeout(r, ms));
const fin = (codigo) => { try { chrome.kill(); } catch {} setTimeout(() => { try { rmSync(tmp, { recursive: true, force: true }); } catch {} process.exit(codigo); }, 400); };

let version;
for (let i = 0; i < 80 && !version; i++) { try { version = await (await fetch(`http://127.0.0.1:${PUERTO}/json/version`)).json(); } catch { await espera(250); } }
if (!version) { console.log('No arranca Chrome'); fin(1); }
const ws = new WebSocket(version.webSocketDebuggerUrl);
await new Promise(r => ws.onopen = r);
let n = 0; const pend = {};
const cmd = (method, params = {}, sessionId) => new Promise(r => {
  const id = ++n; pend[id] = r; ws.send(JSON.stringify({ id, method, params, ...(sessionId ? { sessionId } : {}) }));
});
ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id && pend[d.id]) { pend[d.id](d.result || { error: d.error }); delete pend[d.id]; } };
const conLimite = (p, ms) => Promise.race([p, espera(ms).then(() => undefined)]);

async function pestana() {
  const { targetId } = await cmd('Target.createTarget', { url: 'about:blank' });
  const { sessionId } = await cmd('Target.attachToTarget', { targetId, flatten: true });
  await cmd('Page.enable', {}, sessionId); await cmd('Runtime.enable', {}, sessionId);
  return { targetId, sessionId };
}
const cerrar = t => cmd('Target.closeTarget', { targetId: t.targetId });

const letras = {};   // familia → data: URI (cada letra se descarga una vez)
async function letra(f) {
  if (!(f in letras)) {
    letras[f] = (async () => {
      try {
        const r = await fetch(`https://tikzjax.com/bakoma/ttf/${f}.ttf`);
        return r.ok ? 'data:font/ttf;base64,' + Buffer.from(await r.arrayBuffer()).toString('base64') : null;
      } catch { return null; }
    })();
  }
  return letras[f];
}
const esc = s => s.replace(/<\/script/gi, '<\\/script');

async function dibujar(t, k, pes) {
  const libs = (t.bibliotecas || '').split(',').map(s => s.trim()).filter(s => s && s !== 'babel');
  const cuerpo = (libs.length ? `\\usetikzlibrary{${libs.join(',')}}\n` : '') + (t.preambulo || '') + '\n' + t.codigo;
  const html = join(tmp, `d${k}.html`);
  writeFileSync(html, `<!doctype html><html><head><meta charset="utf-8">
<link rel="stylesheet" type="text/css" href="https://tikzjax.com/v1/fonts.css">
<script src="https://tikzjax.com/v1/tikzjax.js"></script></head><body>
<script type="text/tikz">
${esc(cuerpo)}
</script></body></html>`);
  await cmd('Page.navigate', { url: pathToFileURL(html).href }, pes.sessionId);
  const limite = Date.now() + LIMITE;
  while (Date.now() < limite) {
    await espera(700);
    // (mientras TeX trabaja, la página no responde: cada consulta, con su propio límite)
    const r = await conLimite(cmd('Runtime.evaluate', { returnByValue: true, expression:
      `(() => { const s = document.querySelector('body svg'); return s && s.querySelector('*') ? s.outerHTML : null; })()` }, pes.sessionId), 4000);
    const svg = r?.result?.value;
    if (svg) return svg;
  }
  return null;
}

// En las letras matemáticas de TeX (cmmi), el punto y la coma están en las posiciones de «:» y «;» (en las de «.» y «,»
// hay ▷ y un gancho), pero TikZJax los escribe como «.» y «,»: con la letra incrustada, «0.5» salía «0▷5».
const puntuacionMatematica = svg => svg.replace(/(font-family:\s*cmmi\d+;?"[^>]*>)([^<]*)/g,
  (m, a, t) => a + t.replace(/\./g, ':').replace(/,/g, ';'));

async function guardar(t, svg) {
  svg = puntuacionMatematica(svg);
  const familias = [...new Set([...svg.matchAll(/font-family:\s*([A-Za-z0-9]+)/g)].map(m => m[1]))];
  const caras = [];
  for (const f of familias) { const u = await letra(f); if (u) caras.push(`@font-face{font-family:${f};src:url(${u}) format("truetype");}`); }
  if (!/xmlns=/.test(svg)) svg = svg.replace('<svg', '<svg xmlns="http://www.w3.org/2000/svg"');
  if (caras.length) svg = svg.replace(/<svg([^>]*)>/, m => `${m}<defs><style>${caras.join('')}</style></defs>`);
  writeFileSync(t.salida, svg + '\n');
}

let siguiente = 0, hechos = 0;
async function trabajador() {
  let pes = await pestana();
  while (siguiente < trabajos.length) {
    const k = siguiente++, t = trabajos[k];
    let svg = null;
    try { svg = await dibujar(t, k, pes); } catch { svg = null; }
    if (svg) { await guardar(t, svg); hechos++; console.log(`✓ ${t.salida}`); }
    else {   // (una pestaña atascada en TeX no se recupera: otra nueva)
      console.log(`✗ ${t.salida}`);
      await conLimite(cerrar(pes), 3000); pes = await pestana();
    }
  }
  await conLimite(cerrar(pes), 3000);
}
await Promise.all(Array.from({ length: PARALELO }, trabajador));
console.log(`${hechos} de ${trabajos.length} dibujos`);
fin(0);

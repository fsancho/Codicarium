// navegador.mjs — la parte de la EDICIÓN EN PDF Y EPUB que necesita un navegador (PLAN.md §10.11): abre las páginas del
// códice en Chrome sin ventana, como las ve el lector, y se queda con lo que IMPRIMIRÍA; y convierte en PDF el libro
// entero que arma edicion.jl. Lo llama edicion.jl; no se usa solo.
//
//   node navegador.mjs extraer <raíz del códice> <salida.json> <web o ""> <carpeta> [<carpeta> …]
//       Cada capítulo (Temas/<carpeta>/index.html), en orden: su texto ya dibujado (markdeep, las citas, los resultados
//       guardados, las pestañas desplegadas…), sin lo que es solo para la pantalla (botones, barras, globos: lo que su
//       estilo de impresión esconde), con las fórmulas en SVG (MathJax), las figuras de un lienzo como imágenes, los
//       identificadores con el nombre del capítulo delante (para juntarlos sin choques) y los enlaces entre capítulos
//       como enlaces internos («#Carpeta--ancla»); los demás, a la web del códice. Además, las hojas de estilo de todas
//       las páginas. Salida: {estilos: {enlaces, textos}, capitulos: [{carpeta, titulo, html, error}]}.
//   node navegador.mjs pdf <libro.html> <salida.pdf> <texto del pie>
//       Imprime el libro entero a PDF (A4, con el número de página al pie; los marcadores los añade edicion.jl).
//
// Chrome: el de siempre, o el de la variable CHROME. Necesita conexión (markdeep y MathJax vienen de su CDN).
import { spawn } from 'node:child_process';
import { mkdtempSync, readFileSync, writeFileSync, existsSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { pathToFileURL } from 'node:url';
import { createServer } from 'node:net';

const [modo, ...args] = process.argv.slice(2);
if (!['extraer', 'pdf'].includes(modo)) {
  console.error('Uso: node navegador.mjs extraer <raíz> <salida.json> <web> <carpeta>… | pdf <libro.html> <salida.pdf> <pie>');
  process.exit(2);
}
const candidatos = [process.env.CHROME,
  'C:/Program Files/Google/Chrome/Application/chrome.exe', 'C:/Program Files (x86)/Google/Chrome/Application/chrome.exe',
  'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe',
  '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome', '/usr/bin/google-chrome', '/usr/bin/chromium', '/usr/bin/chromium-browser'];
const CHROME = candidatos.find(c => c && existsSync(c));
if (!CHROME) { console.error('No encuentro Chrome: indica su ruta en la variable CHROME'); process.exit(2); }

// un puerto libre para la depuración (nunca uno fijo) y un perfil propio, que se borra al acabar
const puerto = await new Promise(r => { const s = createServer().listen(0, '127.0.0.1', () => { const p = s.address().port; s.close(() => r(p)); }); });
const perfil = mkdtempSync(join(tmpdir(), 'codice-edicion-'));
// (en una acción de GitHub —variable CI—, sin la «caja de arena» de Chrome, que los servidores de Linux no siempre le dejan
// montar: ahí solo abre las páginas del propio códice)
const chrome = spawn(CHROME, ['--headless=new', `--remote-debugging-port=${puerto}`, `--user-data-dir=${perfil}`,
  '--allow-file-access-from-files', '--window-size=1100,1400', '--no-first-run', '--no-default-browser-check',
  ...(process.env.CI ? ['--no-sandbox'] : []), 'about:blank'],
  { stdio: 'ignore' });
const espera = ms => new Promise(r => setTimeout(r, ms));
const acabar = codigo => { try { chrome.kill(); } catch { }
  setTimeout(() => { try { rmSync(perfil, { recursive: true, force: true }); } catch { } process.exit(codigo); }, 400); };

let lista;
for (let i = 0; i < 120 && !lista; i++) { try { lista = await (await fetch(`http://127.0.0.1:${puerto}/json`)).json(); } catch { await espera(250); } }
if (!lista || !lista.some(t => t.type === 'page')) { console.error('Chrome no ha respondido en 30 s.'); acabar(1); }
const ws = new WebSocket(lista.find(t => t.type === 'page').webSocketDebuggerUrl);
await new Promise(r => ws.onopen = r);
let n = 0; const pend = {};
const cmd = (method, params = {}) => new Promise(r => { const id = ++n; pend[id] = r; ws.send(JSON.stringify({ id, method, params })); });
ws.onmessage = m => { const d = JSON.parse(m.data); if (d.id && pend[d.id]) { pend[d.id](d.result ?? { error: d.error }); delete pend[d.id]; } };
const evaluar = async (expr, arg) => {
  const r = await cmd('Runtime.evaluate', { expression: arg === undefined ? expr : `(${expr})(${JSON.stringify(arg)})`,
    returnByValue: true, awaitPromise: true, timeout: 180000 });
  if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text);
  return r.result?.value;
};
const abrir = async url => { await cmd('Page.navigate', { url }); };
await cmd('Page.enable'); await cmd('Runtime.enable');

// ── Lo que se hace DENTRO de cada capítulo, ya dibujado ──
const CONGELAR = async o => {
  const espera = ms => new Promise(r => setTimeout(r, ms));
  // 1. Que termine de dibujarse: markdeep (el artículo), MathJax, y que el artículo deje de cambiar (las citas, las
  //    notas al margen, los resultados guardados llegan después)
  //    (markdeep-plus avisa con libroPaginaLista; MathJax solo se carga si la página tiene fórmulas)
  for (let i = 0; i < 160 && !(document.querySelector('#article') && window.libroPaginaLista); i++) await espera(250);
  const art = document.querySelector('#article');
  if (!art) return { error: 'la página no se ha dibujado' };
  const conMathJax = () => window.MathJax && MathJax.startup && MathJax.startup.promise;
  for (let i = 0; i < 6 && !conMathJax(); i++) await espera(250);
  if (conMathJax()) try { await MathJax.startup.promise; } catch { }
  for (let i = 0, antes = -1, quieto = 0; i < 60 && quieto < 3; i++) {
    await espera(400);
    const ahora = art.innerHTML.length;
    quieto = ahora === antes ? quieto + 1 : 0; antes = ahora;
  }
  art.querySelectorAll('details').forEach(d => d.open = true);

  // 2. Las fórmulas, a un marcador con su TeX (las dibuja en SVG la otra página)
  const formulas = [];
  for (const it of (conMathJax() && MathJax.startup.document ? MathJax.startup.document.getMathItemsWithin(art) : [])) {
    const nodo = it.typesetRoot;
    if (!nodo || !nodo.isConnected) continue;
    const m = document.createElement(it.display ? 'div' : 'span');
    m.className = it.display ? 'formula-impresa bloque' : 'formula-impresa';
    m.setAttribute('data-f', formulas.length);
    formulas.push({ tex: it.math, display: !!it.display });
    nodo.replaceWith(m);
  }

  // 2b. Las figuras de plotly (las de «live interactivo»), a una imagen: su SVG puede ocupar megas (miles de puntos) y
  //     las de 3D son WebGL, que no se imprime
  if (window.Plotly && Plotly.toImage) for (const gd of [...art.querySelectorAll('.js-plotly-plot')]) {
    try {
      const r = gd.getBoundingClientRect();
      const ancho = Math.round(r.width || gd._fullLayout?.width || 700), alto = Math.round(r.height || gd._fullLayout?.height || 450);
      const url = await Plotly.toImage(gd, { format: 'png', width: ancho, height: alto, scale: 2 });
      const img = document.createElement('img'); img.src = url; img.className = 'figura-impresa';
      img.style.width = ancho + 'px'; img.style.maxWidth = '100%';
      gd.replaceWith(img);
    } catch { }
  }

  // 3. Lo que no se puede imprimir tal cual: los lienzos (a imagen, si tienen algo dibujado), los créditos de las
  //    imágenes (de globo a pie), el glosario y las pestañas (sus títulos, como un rótulo)
  for (const c of art.querySelectorAll('canvas')) {
    let url = null;
    try {
      if (c.width && c.height) {
        const k = document.createElement('canvas'); k.width = c.width; k.height = c.height;
        const g = k.getContext('2d'); g.drawImage(c, 0, 0);
        const px = g.getImageData(0, 0, k.width, k.height).data;
        let algo = false; for (let i = 3; i < px.length; i += 4 * 97) if (px[i]) { algo = true; break; }
        if (algo) url = k.toDataURL('image/png');
      }
    } catch { }
    if (url) {
      const img = document.createElement('img'); img.src = url; img.className = 'lienzo-impreso';
      img.style.width = (c.getBoundingClientRect().width || c.width) + 'px';
      c.replaceWith(img);
    } else c.remove();
  }
  for (const cr of art.querySelectorAll('.credito-imagen')) {
    const texto = (cr.querySelector('.credito-globo') || cr).textContent.replace(/\s+/g, ' ').trim();
    const s = document.createElement('span'); s.className = 'credito-impreso'; s.textContent = texto;
    cr.replaceWith(s);
  }
  for (const g of art.querySelectorAll('.glosario, .ayuda-nombre')) g.replaceWith(...g.childNodes);
  for (const l of art.querySelectorAll('.tabs > label')) {
    const p = document.createElement('p'); p.className = 'pestana-titulo'; p.innerHTML = l.innerHTML; l.replaceWith(p);
  }

  // 4. Fuera lo que el estilo de IMPRESIÓN esconde (la página se mira con el medio «print»: botones, barras, avisos de
  //    la pantalla…) y lo que solo sirve en ella
  const ocultos = [...art.querySelectorAll('*')].filter(e => !(e instanceof SVGElement) && getComputedStyle(e).display === 'none');
  ocultos.forEach(e => e.remove());
  art.querySelectorAll('button, input, select, textarea, iframe, script, noscript, style, template, .cap-nav, .avance-pie, .cap-presentaciones')
    .forEach(e => e.remove());

  // 4b. Las imágenes, más ligeras (el libro entero las lleva todas): las de más de 1400 píxeles de ancho (lo que pide
  //     una página A4 bien impresa), a ese ancho; y las que pesan, recomprimidas: en JPEG las fotos (y las que ya lo
  //     eran), en PNG los dibujos y las que tienen transparencia. Las animaciones (GIF) se quedan en su primer
  //     fotograma, el que saldría en el papel. Solo se cambia la que gana; las SVG, tal cual.
  const ANCHO = 1400, PESO = 150 * 1024;
  const leer = src => new Promise(res => {
    const x = new XMLHttpRequest(); x.open('GET', src); x.responseType = 'blob';
    x.onload = () => res(x.status === 0 || x.status === 200 ? x.response : null); x.onerror = () => res(null);
    try { x.send(); } catch { res(null); }
  });
  const aDatos = b => new Promise(res => { const f = new FileReader(); f.onload = () => res(f.result); f.onerror = () => res(null); f.readAsDataURL(b); });
  const imagenes = { cambiadas: 0, antes: 0, despues: 0 }, hechas = new Map();
  for (const img of art.querySelectorAll('img[src]')) {
    const src = img.src;
    if (/\.svg([?#]|$)/i.test(src) || /^data:image\/svg/i.test(src)) continue;
    if (hechas.has(src)) { const u = hechas.get(src); if (u) img.src = u; continue; }
    hechas.set(src, null);
    try {
      const b = await leer(src);
      if (!b || /svg/.test(b.type)) continue;
      const bm = await createImageBitmap(b);
      const k = Math.min(1, ANCHO / bm.width);
      if (k === 1 && b.size < PESO) continue;
      const w = Math.max(1, Math.round(bm.width * k)), h = Math.max(1, Math.round(bm.height * k));
      const c = new OffscreenCanvas(w, h), g = c.getContext('2d');
      g.imageSmoothingQuality = 'high'; g.drawImage(bm, 0, 0, w, h);
      const px = g.getImageData(0, 0, w, h).data;
      let transparente = false;
      for (let i = 3; i < px.length; i += 4) if (px[i] < 255) { transparente = true; break; }
      let mejor = await c.convertToBlob({ type: 'image/png' });
      if (!transparente) {
        const jpg = await c.convertToBlob({ type: 'image/jpeg', quality: 0.85 });
        if (/jpe?g/.test(b.type) || jpg.size < 0.6 * mejor.size) mejor = jpg;
      }
      if (mejor.size < 0.85 * b.size) {
        const u = await aDatos(mejor);
        if (!u) continue;
        hechas.set(src, u); img.src = u;
        imagenes.cambiadas++; imagenes.antes += b.size; imagenes.despues += mejor.size;
      }
    } catch { }
  }

  // 5. Identificadores con el capítulo delante, y los enlaces: entre capítulos del libro, internos; lo demás del
  //    códice, a su web; lo que apunta al servidor del lector, sin enlace
  const pre = o.carpeta + '--';
  art.querySelectorAll('a[name]').forEach(a => { if (!a.id) a.id = a.getAttribute('name'); a.removeAttribute('name'); });
  art.querySelectorAll('[id]').forEach(e => e.id = pre + e.id);
  const raiz = decodeURIComponent(new URL(o.raiz).pathname);
  for (const a of art.querySelectorAll('a[href]')) {
    const h = a.getAttribute('href');
    if (/^(mailto|javascript|data):/i.test(h)) { if (/^javascript:/i.test(h)) a.removeAttribute('href'); continue; }
    let u; try { u = new URL(h, location.href); } catch { a.removeAttribute('href'); continue; }
    if (u.protocol === 'file:') {
      const ruta = decodeURIComponent(u.pathname);
      const rel = ruta.startsWith(raiz) ? ruta.slice(raiz.length) : null;
      const m = rel && rel.match(/^Temas\/([^/]+)\/(index\.html)?$/);
      if (m && o.carpetas.includes(m[1])) a.setAttribute('href', '#' + m[1] + (u.hash.length > 1 ? '--' + u.hash.slice(1) : ''));
      else if (rel !== null && o.web) a.setAttribute('href', new URL(rel.split('/').map(encodeURIComponent).join('/') + u.search + u.hash, o.web).href);
      else a.removeAttribute('href');
    } else if (/^(127\.0\.0\.1|localhost)$/.test(u.hostname)) a.removeAttribute('href');
    else a.setAttribute('href', u.href);
  }
  for (const img of art.querySelectorAll('img[src]')) img.setAttribute('src', img.src);   // (la dirección completa)

  // 6. Atributos que no hacen falta fuera de la página
  for (const e of art.querySelectorAll('*')) {
    for (const at of [...e.attributes]) {
      if (/^(data-src-line|tabindex|ctxtmenu_counter|contenteditable|draggable|loading)$/i.test(at.name) || /^on/i.test(at.name)) e.removeAttribute(at.name);
    }
  }
  art.querySelectorAll('.nota-colocada').forEach(e => e.style.removeProperty('top'));

  const s = new XMLSerializer();
  const res = { titulo: document.title, html: [...art.childNodes].map(x => s.serializeToString(x)).join(''), formulas, imagenes };
  {
    res.estilos = {
      enlaces: [...document.querySelectorAll('link[rel~=stylesheet]')].map(l => l.href),
      textos: [...document.querySelectorAll('style')].filter(x => !/^(MJX-|velo-carga|markdeepCarrierStyle)/.test(x.id || '') &&
        !/CtxtMenu_/.test(x.textContent.slice(0, 200))).map(x => x.textContent)
    };
  }
  return res;
};

// ── La página que dibuja las fórmulas en SVG (MathJax, con la configuración de las páginas y cada trazo en su SVG:
//    así cada fórmula va sola, también en un EPUB) ──
const PAGINA_MATHJAX = `<!DOCTYPE html><meta charset="utf-8"><script>
MathJax = {loader: {load: ['input/tex', 'output/svg', '[tex]/mathtools', '[tex]/boldsymbol', '[tex]/color', '[tex]/cancel']},
  tex: {packages: {'[+]': ['mathtools', 'boldsymbol', 'color', 'cancel']}, tags: 'ams'},
  svg: {fontCache: 'none'}, startup: {typeset: false}};
</script><script src="https://cdn.jsdelivr.net/npm/mathjax@3/es5/startup.js"></script>`;
const DIBUJAR = async lista => {
  await MathJax.startup.promise;
  MathJax.texReset();                                   // (la numeración de las ecuaciones, por capítulo)
  const s = new XMLSerializer(), salida = [];
  for (const f of lista) {
    try {
      const nodo = await MathJax.tex2svgPromise(f.tex, { display: f.display });
      const svg = nodo.querySelector('svg');
      if (nodo.querySelector('[data-mjx-error]')) throw new Error(nodo.textContent);
      svg.setAttribute('role', 'img'); svg.setAttribute('aria-label', f.tex);
      salida.push(s.serializeToString(svg));
    } catch (e) { salida.push(null); }
  }
  return salida;
};

if (modo === 'extraer') {
  const [raiz, fichero, web, ...carpetas] = args;
  const raizUrl = pathToFileURL(raiz.endsWith('/') || raiz.endsWith('\\') ? raiz : raiz + '/').href;
  await cmd('Emulation.setEmulatedMedia', { media: 'print' });
  const resultado = { estilos: null, capitulos: [] };
  for (const carpeta of carpetas) {
    await abrir(new URL(`Temas/${encodeURIComponent(carpeta)}/index.html`, raizUrl).href);
    await espera(1500);
    let r;
    try { r = await evaluar(CONGELAR.toString(), { carpeta, carpetas, web, raiz: raizUrl, estilos: true }); }
    catch (e) { r = { error: String(e.message || e) }; }
    // (las hojas de estilo de TODOS: algunas solo las carga la página que las usa, como la de los bloques ejecutables)
    if (r.estilos) {
      resultado.estilos ??= { enlaces: [], textos: [] };
      for (const x of r.estilos.enlaces) if (!resultado.estilos.enlaces.includes(x)) resultado.estilos.enlaces.push(x);
      for (const x of r.estilos.textos) if (!resultado.estilos.textos.includes(x)) resultado.estilos.textos.push(x);
      delete r.estilos;
    }
    resultado.capitulos.push({ carpeta, ...r });
    const mb = x => (x / 1048576).toFixed(1).replace('.', ',') + ' MB';
    const im = r.imagenes;
    console.log(`  ${carpeta}: ${r.error ? 'ERROR ' + r.error : (r.formulas.length + ' fórmulas' +
      (im && im.cambiadas ? `; ${im.cambiadas} imágenes aligeradas, de ${mb(im.antes)} a ${mb(im.despues)}` : ''))}`);
    delete r.imagenes;
  }
  // las fórmulas de todos, en SVG
  const pagina = join(perfil, 'mathjax.html');
  writeFileSync(pagina, PAGINA_MATHJAX);
  await abrir(pathToFileURL(pagina).href);
  for (let i = 0; i < 120; i++) { await espera(250); if (await evaluar('!!(window.MathJax && MathJax.startup && MathJax.startup.promise)')) break; }
  for (const c of resultado.capitulos) {
    if (!c.formulas) continue;
    const svgs = await evaluar(DIBUJAR.toString(), c.formulas);
    const fallos = svgs.filter(x => x === null).length;
    if (fallos) console.log(`  ${c.carpeta}: ${fallos} fórmulas no se han podido dibujar (quedan en TeX)`);
    c.html = c.html.replace(/<(span|div) xmlns="http:\/\/www\.w3\.org\/1999\/xhtml" class="formula-impresa( bloque)?" data-f="(\d+)"><\/\1>|<(span|div) class="formula-impresa( bloque)?" data-f="(\d+)"><\/\4>/g,
      (todo, e1, b1, i1, e2, b2, i2) => {
        const i = +(i1 ?? i2), bloque = !!(b1 ?? b2), f = c.formulas[i], svg = svgs[i];
        const dentro = svg ?? (f.tex.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'));
        return bloque ? `<div class="formula-impresa bloque">${dentro}</div>` : `<span class="formula-impresa">${dentro}</span>`;
      });
    c.formulas = c.formulas.length;
  }
  writeFileSync(fichero, JSON.stringify(resultado));
  acabar(0);
} else {
  const [html, fichero, pie] = args;
  await abrir(pathToFileURL(html).href);
  // (que carguen sus letras y sus imágenes)
  for (let i = 0; i < 240; i++) {
    await espera(250);
    if (await evaluar(`document.readyState === 'complete' && [...document.images].every(i => i.complete)`)) break;
  }
  await evaluar('document.fonts.ready.then(() => true)');
  const escapar = t => t.replace(/&/g, '&amp;').replace(/</g, '&lt;');
  const r = await cmd('Page.printToPDF', {
    printBackground: true, preferCSSPageSize: true, displayHeaderFooter: true,
    // (sin etiquetar: en un códice grande, la estructura etiquetada son decenas de megas; los marcadores, que Chrome
    // solo saca de ella, los pone edicion.jl)
    generateTaggedPDF: false,
    headerTemplate: '<span></span>',
    footerTemplate: `<div style="width:100%; font: 8px Georgia, serif; color: #888; padding: 0 14mm; display: flex; justify-content: space-between">
      <span>${escapar(pie || '')}</span><span class="pageNumber"></span></div>`,
    transferMode: 'ReturnAsBase64'
  });
  if (!r.data) { console.error('Chrome no ha podido hacer el PDF: ' + JSON.stringify(r.error || r)); acabar(1); }
  else { writeFileSync(fichero, Buffer.from(r.data, 'base64')); console.log(`  PDF: ${fichero}`); acabar(0); }
}

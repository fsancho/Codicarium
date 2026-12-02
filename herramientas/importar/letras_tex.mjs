// letras_tex.mjs — LOS SIGNOS DE TeX EN SU CASILLA, en los SVG de TikZJax (lo usa tikz.mjs al guardar cada dibujo).
//   node herramientas/importar/letras_tex.mjs a.svg b.svg …     repara SVG ya hechos (los ya reparados no se tocan)
//
// TikZJax escribe cada signo de TeX como un carácter Unicode (α, ↦, ψ…, con sus tablas de cada codificación de TeX),
// pero las letras que lleva el SVG (las de BaKoMa, que el navegador necesita para dibujar como TeX) tienen cada signo en
// su CASILLA de TeX: la 0–9 en U+00A1…, la 11–32 en U+00AE…, la 127 en U+00C4 y las demás en la suya. Con el carácter
// Unicode, el navegador dibuja otro signo de la letra (el punto de una fórmula salía ▷: «0▷5» por «0.5») o lo busca en
// otra letra, con otro ancho (la flecha de \mapsto se montaba en lo que sigue). Y los delimitadores grandes (cmex, de
// \big( o \left() los traduce con la tabla de otra codificación: \big( salía «`». Aquí se deshace su tabla: cada
// carácter vuelve a su posición de TeX y se escribe en la casilla de la letra.
//
// Las tablas se leen, como DATOS, del tikzjax.js de tikzjax.com (el mismo que dibuja: siguen a su versión). Sin internet
// o si cambia su forma, el SVG se deja como está (y se avisa una vez).
import { readFileSync, writeFileSync } from 'node:fs';
import { pathToFileURL } from 'node:url';

const MARCA = 'data-letras-tex="1"';   // (un SVG ya corregido no se corrige otra vez)
let tablas;                            // promesa: {letra → (carácter → posición de TeX)} o null

function leerTablas(js) {
  const objeto = i => { let d = 0; for (let j = i; j < js.length; j++) { if (js[j] === '{') d++; else if (js[j] === '}' && !--d) return js.slice(i, j + 1); } };
  const datos = t => {
    if (!t || !/^[{}\w:,"]*$/.test(t)) throw new Error('no es una tabla');
    return JSON.parse(t.replace(/([{,])(\w+):/g, '$1"$2":'));
  };
  const codificaciones = datos(objeto(js.indexOf('{10037936:')));     // codificación → (posición → Unicode)
  const letras = datos(objeto(js.search(/\{cmb10:"[0-9a-f]{8}"/)));  // letra → codificación
  const inversa = {};
  for (const [letra, cod] of Object.entries(letras)) {
    const t = codificaciones[cod]; if (!t) continue;
    const inv = new Map();
    for (let p = 0; p < 128; p++) { const u = t[p]; if (u && !inv.has(u)) inv.set(u, p); }
    inversa[letra] = inv;
  }
  return inversa;
}

function cargar() {
  tablas ??= (async () => {
    try {
      const r = await fetch('https://tikzjax.com/v1/tikzjax.js');
      if (!r.ok) throw new Error(`HTTP ${r.status}`);
      return leerTablas(await r.text());
    } catch (e) {
      console.log(`(no puedo leer las tablas de TikZJax: ${e.message}; los signos de TeX se quedan como los deja)`);
      return null;
    }
  })();
  return tablas;
}

// La casilla de las letras de BaKoMa para la posición p de TeX. (La 10 iría en U+00AD, el guion invisible, que el
// navegador no dibuja: esa se deja con su carácter Unicode.)
const casilla = p => p <= 9 ? 0xA1 + p : p === 10 ? null : p <= 32 ? 0xA3 + p : p === 127 ? 0xC4 : p;

const ENTIDADES = { lt: '<', gt: '>', amp: '&', quot: '"', apos: "'", nbsp: ' ' };
const leerTexto = t => t.replace(/&(#x[0-9a-f]+|#\d+|\w+);/gi, (m, e) =>
  e[0] !== '#' ? (ENTIDADES[e] ?? m) : String.fromCodePoint(e[1] === 'x' || e[1] === 'X' ? parseInt(e.slice(2), 16) : Number(e.slice(1))));
const escribirTexto = t => t.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

export async function corregirLetras(svg) {
  if (svg.includes(MARCA)) return svg;
  const inv = await cargar();
  if (!inv) return svg;
  const nuevo = svg.replace(/(font-family:\s*([A-Za-z0-9]+);?"[^>]*>)([^<]*)/g, (m, a, letra, texto) => {
    const t = inv[letra];
    if (!t) return m;
    let s = '';
    for (const c of leerTexto(texto)) {
      const p = t.get(c.codePointAt(0));
      const k = p === undefined ? null : casilla(p);
      s += k === null ? c : String.fromCodePoint(k);
    }
    return a + escribirTexto(s);
  });
  return nuevo.replace(/<svg\b/, `<svg ${MARCA}`);
}

// Desde la línea de órdenes: repara los SVG que se le den
if (import.meta.url === pathToFileURL(process.argv[1]).href) {
  for (const f of process.argv.slice(2)) {
    const s = readFileSync(f, 'utf8');
    if (s.includes(MARCA)) { console.log(`= ${f} (ya estaba)`); continue; }
    const n = await corregirLetras(s);
    if (n === s) { console.log(`✗ ${f}`); continue; }
    writeFileSync(f, n);
    console.log(`✓ ${f}`);
  }
}

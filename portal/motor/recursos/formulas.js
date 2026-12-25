// portal/motor/recursos/formulas.js — LAS FÓRMULAS de los nombres y las definiciones de los conceptos (portada.js e
// index-rerum.html): las de $…$, dibujadas con MathJax, que solo se pide cuando va a salir la primera. Mientras llega, el
// texto espera sin verse (nunca se enseña el LaTeX); si no llega, sale en texto corriente, el que hace sin_latex (portada.jl).
//   FORMULAS.html(texto, llano)   el HTML de un texto (sin fórmulas, el texto escapado); `llano`, el mismo en texto corriente
//   FORMULAS.dibujar(nodo)        dibuja las que haya dentro de `nodo`, ya puesto en la página
window.FORMULAS = (() => {
const esc = s => String(s ?? '').replace(/[&<>"]/g, c => ({'&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;'})[c]);
const SITIOS = ['https://cdn.jsdelivr.net/npm/mathjax@3/es5/', 'https://unpkg.com/mathjax@3/es5/'], ESPERA = 8000;
let mathjax = null, cola = Promise.resolve();
// (una fórmula y lo que lleva pegado —una coma, un paréntesis—, en la misma línea)
const html = (texto, llano) => !/\$[^$]+\$/.test(texto ?? '') ? esc(texto) :
  `<span class="con-formulas" data-llano="${esc(llano ?? texto)}">${String(texto).split(/([^\s$]*(?:\$[^$]+\$[^\s$]*)+)/).map((s, k) => k % 2 ? '<span class="junto">' + esc(s).replace(/\$([^$]+)\$/g, '\\($1\\)') + '</span>' : esc(s)).join('')}</span>`;
function pedir(k = 0) {
  // (sin dibujar la página entera al llegar, y sin su menú: haría de cada fórmula una parada del tabulador, también dentro de un botón)
  window.MathJax = {startup: {typeset: false}, options: {enableMenu: false}, chtml: {scale: .93}};
  return new Promise((ya, mal) => { const s = document.createElement('script'); s.src = SITIOS[k] + 'tex-chtml.js'; s.onload = ya; s.onerror = mal; document.head.append(s); })
    .then(() => MathJax.startup.promise).catch(e => { if (k + 1 < SITIOS.length) return pedir(k + 1); throw e; });
}
function dibujar(nodo) {
  const textos = [...nodo.querySelectorAll('.con-formulas:not(.lista)')]; if (!textos.length) return;
  const llanos = () => textos.forEach(t => { if (!t.classList.contains('lista')) { t.textContent = t.dataset.llano; t.classList.add('lista'); } });
  const tope = setTimeout(llanos, ESPERA);
  mathjax ||= pedir();
  cola = cola.then(() => mathjax).then(() => {
    const quedan = textos.filter(t => t.isConnected && !t.classList.contains('lista')); if (!quedan.length) return;
    MathJax.typesetClear();                                          // (que no recuerde las de textos que ya no están)
    return MathJax.typesetPromise(quedan).then(() => quedan.forEach(t => {
      // (una fórmula más ancha que su párrafo, en un móvil: en su línea, y se desplaza dentro de ella)
      const caja = t.closest('p, li, .desc, h3, button') || t.parentElement;
      t.querySelectorAll('.junto').forEach(j => { if (j.getBoundingClientRect().width > caja.clientWidth) j.classList.add('ancha'); });
      t.classList.add('lista');
    }));
  }).catch(llanos).then(() => clearTimeout(tope));
}
return {html, dibujar};
})();

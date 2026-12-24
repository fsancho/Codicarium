// portal/motor/recursos/itinera.js — la pestaña Itinera: las paradas hechas de cada itinerario (en este navegador, y las
// mismas en todos los idiomas de la biblioteca) y por cuál seguir. Sin JavaScript, la página se lee igual.
(() => {
  const CLAVE = 'biblioteca-itinera', fmt = (s, d) => s.replace(/\{(\w+)\}/g, (_, k) => d[k]);
  const leer = () => { try { return JSON.parse(localStorage.getItem(CLAVE)) || {}; } catch { return {}; } };
  function pintar(caja) {
    const hechas = new Set(leer()[caja.dataset.ruta] || []), tramos = [...caja.querySelectorAll('.tira i')];
    tramos.forEach(i => i.classList.toggle('hecha', hechas.has(i.dataset.k)));
    caja.querySelectorAll('.pueblo').forEach(g => g.classList.toggle('hecha', hechas.has(g.dataset.k)));
    const n = tramos.filter(i => hechas.has(i.dataset.k)).length, todas = n === tramos.length;
    caja.querySelector('.hechas').textContent = !n ? '' : todas ? {{tjs:Hecho entero.}} : fmt({{tjs:Llevas {n} de {total}.}}, {n, total: tramos.length});
    const paradas = [...caja.querySelectorAll('.paradas > li')];
    paradas.forEach(li => { const si = hechas.has(li.dataset.k); li.classList.toggle('hecha', si); li.querySelector('.hecha input').checked = si; });
    const b = caja.querySelector('#seguir'); if (!b) return;
    const k = todas ? 0 : paradas.findIndex(li => !hechas.has(li.dataset.k));
    b.href = '#parada-' + (k + 1);
    b.textContent = !n ? {{tjs:Empezar por la primera parada}} : todas ? {{tjs:Volver al principio}} : fmt({{tjs:Seguir por la parada {n}}}, {n: k + 1});
  }
  const cajas = [...document.querySelectorAll('[data-ruta]')], todo = () => cajas.forEach(pintar);
  cajas.forEach(caja => caja.querySelectorAll('.paradas > li').forEach(li => {
    li.querySelector('label.hecha').hidden = false;
    li.querySelector('.hecha input').onchange = e => {
      const t = leer(), s = new Set(t[caja.dataset.ruta] || []); s[e.target.checked ? 'add' : 'delete'](li.dataset.k); t[caja.dataset.ruta] = [...s];
      try { localStorage.setItem(CLAVE, JSON.stringify(t)); } catch {} pintar(caja); };
  }));
  // (las paradas hechas viajan con los enlaces, por su número: los códices son otras webs, y no ven lo que se guarda en esta;
  //  al volver, las trae la dirección: ?hechas=1.2, o 0 si ninguna)
  const una = document.querySelector('.itinerario[data-ruta]'), q = new URLSearchParams(location.search);
  if (una) {
    const claves = [...una.querySelectorAll('.paradas > li')].map(li => li.dataset.k);
    if (q.has('hechas')) {
      const t = leer(); t[una.dataset.ruta] = q.get('hechas').split('.').map(n => claves[n - 1]).filter(Boolean);
      try { localStorage.setItem(CLAVE, JSON.stringify(t)); } catch {}
      history.replaceState(null, '', location.pathname + location.hash);
    }
    una.querySelector('.paradas').addEventListener('click', e => {
      const a = e.target.closest('a[href*="ruta="]'); if (!a) return;
      const hechas = new Set(leer()[una.dataset.ruta] || []), u = new URL(a.href);
      const n = claves.map((k, i) => hechas.has(k) ? i + 1 : 0).filter(Boolean).join('.');
      if (n) u.searchParams.set('hechas', n); else u.searchParams.delete('hechas');
      a.href = u.href;
    }, true);
  }
  // el mapa de cada itinerario recorre su camino la primera vez que se ve
  if ('IntersectionObserver' in window) {
    const ver = new IntersectionObserver(es => es.forEach(e => { if (!e.isIntersecting) return;
      ver.unobserve(e.target); e.target.classList.replace('espera', 'anda'); }), {threshold: .5});
    document.querySelectorAll('.mapa').forEach(m => { m.classList.add('espera'); ver.observe(m); });
  }
  todo(); addEventListener('storage', todo); addEventListener('pageshow', todo);
})();

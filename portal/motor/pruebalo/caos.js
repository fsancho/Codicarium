// portal/motor/pruebalo/caos.js — figura de la colección «Pruébalo»: el juego del caos. Un punto salta, una y otra vez,
// hasta la mitad del camino hacia uno de los tres vértices, al azar; los vértices se arrastran.
(window.PRUEBALO ||= {})['caos'] = (caja, U) => {
  caja.innerHTML = `<figure class="caos"><canvas width="640" height="440" tabindex="0" role="img" class="se-arrastra" aria-label="${U.esc({{tjs:El juego del caos: arrastra un vértice, o muévelo con las flechas}})}"></canvas><figcaption>${ {{tjs:Arrastra cualquiera de los tres puntos rojos.}} }</figcaption></figure>`;
  const cv = caja.querySelector('canvas'), h = cv.getContext('2d'), V = [[320, 34], [70, 404], [570, 404]]; let cual = 0;
  function dibujar() {
    h.fillStyle = '#fdfcf8'; h.fillRect(0, 0, 640, 440); h.fillStyle = 'rgba(29,58,95,.75)';
    let s = 7, x = V[0][0], y = V[0][1];                      // (siempre los mismos saltos: al arrastrar no parpadea)
    for (let k = 0; k < 32000; k++) { s = s * 16807 % 2147483647; const v = V[s % 3]; x = (x + v[0]) / 2; y = (y + v[1]) / 2; if (k > 20) h.fillRect(x, y, 1.1, 1.1); }
    V.forEach(v => U.punto(h, v[0], v[1], cv));
  }
  const a = (x, y) => { V[cual] = [Math.max(10, Math.min(630, x)), Math.max(10, Math.min(430, y))]; dibujar(); };
  dibujar();
  U.arrastrar(cv, (u, v, empieza) => {
    const x = u * 640, y = v * 440;
    if (empieza) cual = [0, 1, 2].sort((i, j) => Math.hypot(V[i][0] - x, V[i][1] - y) - Math.hypot(V[j][0] - x, V[j][1] - y))[0];
    a(x, y);
  }, (dx, dy) => a(V[cual][0] + 6 * dx, V[cual][1] + 6 * dy));
};

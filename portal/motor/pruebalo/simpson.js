// portal/motor/pruebalo/simpson.js — figura de la colección «Pruébalo»: la paradoja de Simpson. Tres grupos de puntos en
// los que la recta baja y que, juntos, dan una recta que sube; los grupos se arrastran por su punto rojo.
(window.PRUEBALO ||= {})['simpson'] = (caja, U) => {
  caja.innerHTML = `<figure class="caos"><canvas width="640" height="440" tabindex="0" role="img" class="se-arrastra" aria-label="${U.esc({{tjs:Ejercicio y colesterol en tres grupos de edad: arrastra un grupo, o muévelo con las flechas}})}"></canvas><figcaption>${ {{tjs:Arrastra un grupo por su punto rojo.}} } <output></output></figcaption></figure>`;
  const cv = caja.querySelector('canvas'), h = cv.getContext('2d'), dice = caja.querySelector('output');
  const G = [{c: [150, 322], color: '#8a6414', t: {{tjs:20 años}} }, {c: [320, 226], color: '#2f6f4f', t: {{tjs:40 años}} }, {c: [490, 130], color: '#1d3a5f', t: {{tjs:60 años}} }];
  // los puntos de cada grupo, alrededor de su centro (siempre los mismos): al ir a la derecha, bajan
  let s = 11; const azar = () => (s = s * 16807 % 2147483647) / 2147483647 - .5;
  for (const g of G) { g.p = Array.from({length: 26}, (_, k) => { const x = (k / 25 - .5) * 170; return [x, .42 * x + 44 * (azar() + azar())]; });
    const m = [0, 1].map(i => g.p.reduce((a, q) => a + q[i], 0) / 26); g.p = g.p.map(q => [q[0] - m[0], q[1] - m[1]]); }
  // la recta de mínimos cuadrados de unos puntos: [pendiente, altura en x = 0]
  function recta(ps) { const n = ps.length, mx = ps.reduce((a, q) => a + q[0], 0) / n, my = ps.reduce((a, q) => a + q[1], 0) / n;
    const m = ps.reduce((a, q) => a + (q[0] - mx) * (q[1] - my), 0) / ps.reduce((a, q) => a + (q[0] - mx) ** 2, 0); return [m, my - m * mx]; }
  function linea(x1, y1, x2, y2, color, ancho) { h.beginPath(); h.moveTo(x1, y1); h.lineTo(x2, y2); h.strokeStyle = color; h.lineWidth = ancho; h.stroke(); }
  let cual = 0;
  function dibujar() {
    h.fillStyle = '#fdfcf8'; h.fillRect(0, 0, 640, 440); linea(34, 14, 34, 408, '#8b8b8b', 1); linea(34, 408, 628, 408, '#8b8b8b', 1);
    const e = Math.max(1, Math.min(1.65, .8 * 640 / (cv.clientWidth || 640)));      // (en un móvil, las letras más grandes)
    h.font = 17 * e + 'px Georgia, serif'; h.fillStyle = '#555'; h.textAlign = 'right'; h.fillText({{tjs:ejercicio}} + ' →', 628, 430);
    h.save(); h.translate(23, 14); h.rotate(-Math.PI / 2); h.fillText({{tjs:colesterol}} + ' →', 0, 0); h.restore();
    const todos = G.flatMap(g => g.p.map(q => [g.c[0] + q[0], g.c[1] + q[1]])), [m, b] = recta(todos);
    for (const g of G) { h.fillStyle = g.color; h.globalAlpha = .55; for (const q of g.p) { h.beginPath(); h.arc(g.c[0] + q[0], g.c[1] + q[1], 4.5, 0, 7); h.fill(); } h.globalAlpha = 1; }
    h.save(); h.beginPath(); h.rect(35, 14, 593, 393); h.clip(); h.setLineDash([12, 8]); linea(35, m * 35 + b, 628, m * 628 + b, '#b3261e', 3.5); h.restore();
    for (const g of G) { const k = recta(g.p)[0]; linea(g.c[0] - 92, g.c[1] - 92 * k, g.c[0] + 92, g.c[1] + 92 * k, g.color, 3.5);
      h.font = 'bold ' + 18 * e + 'px Georgia, serif'; h.fillStyle = g.color; h.textAlign = 'center'; h.lineWidth = 5; h.strokeStyle = '#fdfcf8';
      const y = g.c[1] < 90 ? g.c[1] + 84 : g.c[1] - 62; h.strokeText(g.t, g.c[0], y); h.fillText(g.t, g.c[0], y); }
    G.forEach(g => U.punto(h, g.c[0], g.c[1], cv));
    // (en el lienzo, hacia abajo crece la y: una pendiente negativa es una recta que sube)
    dice.textContent = m < -.03 ? {{tjs:En cada grupo la recta baja; con todos juntos (la de trazos), sube.}} : m > .03 ? {{tjs:Ahora baja en cada grupo y también con todos juntos.}} : {{tjs:En cada grupo la recta baja; con todos juntos, no se ve nada.}};
  }
  const a = (x, y) => { G[cual].c = [Math.max(130, Math.min(532, x)), Math.max(80, Math.min(345, y))]; dibujar(); };
  dibujar();
  U.arrastrar(cv, (u, v, empieza) => {
    const x = u * 640, y = v * 440, lejos = i => Math.hypot(G[i].c[0] - x, G[i].c[1] - y);
    if (empieza) cual = [0, 1, 2].sort((i, j) => lejos(i) - lejos(j))[0];
    a(x, y);
  }, (dx, dy) => a(G[cual].c[0] + 6 * dx, G[cual].c[1] + 6 * dy));
};

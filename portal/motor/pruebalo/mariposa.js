// portal/motor/pruebalo/mariposa.js — figura de la colección «Pruébalo»: dos comienzos casi iguales en las ecuaciones de
// Lorenz. Arrastrar a los lados mueve el tiempo: arriba, por dónde ha pasado cada uno; abajo, los dos a lo largo del tiempo.
(window.PRUEBALO ||= {})['mariposa'] = (caja, U) => {
  caja.innerHTML = `<figure class="caos"><canvas width="640" height="440" tabindex="0" role="img" class="se-arrastra" aria-label="${U.esc({{tjs:Dos tiempos atmosféricos que empiezan casi igual: arrastra a los lados, o usa las flechas, para mover el tiempo}})}"></canvas><figcaption><output></output></figcaption></figure>`;
  const cv = caja.querySelector('canvas'), h = cv.getContext('2d'), dice = caja.querySelector('output'), DT = .01, FIN = 30, N = FIN / DT;
  const f = ([x, y, z]) => [10 * (y - x), x * (28 - z) - y, x * y - 8 / 3 * z], mas = (p, k, a) => p.map((v, i) => v + a * k[i]);
  function camino(p) {                                         // (Runge–Kutta, de orden cuatro)
    const r = [p];
    for (let n = 0; n < N; n++) { const a = f(p), b = f(mas(p, a, DT / 2)), c = f(mas(p, b, DT / 2)), d = f(mas(p, c, DT)); p = p.map((v, i) => v + DT / 6 * (a[i] + 2 * b[i] + 2 * c[i] + d[i])); r.push(p); }
    return r;
  }
  const A = camino([-6, -6, 24]), B = camino([-5.999, -6, 24]), COLORES = ['#c9a227', '#1d3a5f'];   // (el segundo, encima)
  const lejos = A.findIndex((p, n) => Math.abs(p[0] - B[n][0]) > 5);       // (cuándo se nota a simple vista)
  const X = x => 320 + 13.5 * x, Z = z => 318 - 6.2 * z, T = n => 20 + 600 * n / N, Y = x => 384 - 2.1 * x;
  let t = 800;
  function linea(P, x, y, desde, hasta) { h.beginPath(); for (let n = desde; n <= hasta; n++) h[n > desde ? 'lineTo' : 'moveTo'](x(P[n], n), y(P[n], n)); h.stroke(); }
  function dibujar() {
    const e = Math.max(1, Math.min(1.7, 640 / (cv.clientWidth || 640)));
    h.fillStyle = '#fdfcf8'; h.fillRect(0, 0, 640, 440); h.lineJoin = 'round';
    [B, A].forEach((P, k) => { h.strokeStyle = COLORES[k]; h.lineWidth = (k ? 1.2 : 2.2) * e; h.globalAlpha = .55; linea(P, p => X(p[0]), p => Z(p[2]), 0, t); h.globalAlpha = 1; });
    h.strokeStyle = '#d8d2c2'; h.lineWidth = 1; h.beginPath(); h.moveTo(20, 332); h.lineTo(620, 332); h.stroke();
    [B, A].forEach((P, k) => { h.strokeStyle = COLORES[k]; h.lineWidth = (k ? 1.6 : 3) * e; h.globalAlpha = .18; linea(P, (p, n) => T(n), p => Y(p[0]), t, N); h.globalAlpha = 1; linea(P, (p, n) => T(n), p => Y(p[0]), 0, t); });
    [B, A].forEach((P, k) => { h.beginPath(); h.arc(X(P[t][0]), Z(P[t][2]), (k ? 6 : 9) * e, 0, 7); h.fillStyle = COLORES[k]; h.fill(); h.lineWidth = 1.5; h.strokeStyle = '#fff'; h.stroke(); });
    h.strokeStyle = '#b3261e'; h.lineWidth = 1.5 * e; h.beginPath(); h.moveTo(T(t), 338); h.lineTo(T(t), 430); h.stroke(); U.punto(h, T(t), 384, cv);
    dice.textContent = (t < lejos ? {{tjs:Tiempo {n}: van juntos. Arrastra a la derecha.}} : {{tjs:Tiempo {n}: cada uno va por su lado. Al empezar se diferenciaban en una milésima.}}).replace('{n}', U.numero(t * DT, 1));
  }
  const pon = n => { t = Math.max(1, Math.min(N, Math.round(n))); dibujar(); };
  dibujar();
  U.arrastrar(cv, u => pon((u * 640 - 20) / 600 * N), (dx, dy) => pon(t + 25 * (dx - dy)));
};

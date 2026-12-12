// Sin actualización en cascada: se ejecutan los dos primeros bloques y se vuelve a ejecutar el primero
await hasta(() => qq('.ej-barra').length, 20000); await esperar(1500);
const [a, b] = qq('.ej');
const salida = ej => { const s = ej.querySelector('.ej-salida'); return s && !s.hidden && s.textContent.trim(); };
pulsar(b.querySelector('.ej-barra button'));            // (ejecuta antes el primero)
await hasta(() => salida(a) && salida(b), 90000); await esperar(800);
pulsar(a.querySelector('.ej-barra button'));
await hasta(() => document.body.innerText.includes('Ejecutarlos'), 30000); await esperar(1000);
marcoDe([a, b], {izq: 15, der: 15, arr: 15, aba: 15});

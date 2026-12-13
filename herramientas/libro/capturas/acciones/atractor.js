// JavaScript que llama a Julia: el atractor con deslizadores (necesita el servidor del códice)
await hasta(() => qq('.ej-barra').length, 20000); await esperar(1500);
const h = qq('h3').find(x => x.textContent.includes('El atractor'));
const b = qq('.ej').find(x => (h.compareDocumentPosition(x) & Node.DOCUMENT_POSITION_FOLLOWING) && /deslizador/.test(x.textContent));
scrollTo(0, 0);
pulsar(b.querySelector('.ej-barra button'));
await hasta(() => b.querySelector('canvas'), 180000);
await esperar(8000);
marcoDentro(b, [b.querySelector('.ej-barra'), ...b.querySelectorAll('input[type=range]'), b.querySelector('canvas')], {izq: 15, der: 15, arr: 1, aba: 15});
scrollTo(0, 0); await esperar(500);

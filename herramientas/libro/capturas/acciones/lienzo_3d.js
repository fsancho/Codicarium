// El lienzo vivo en 3D (three.js): la barra del bloque ejecutado y su escena (el código está en la página)
await hasta(() => qq('.ej-barra').length, 20000); await esperar(1500);
const h = qq('h3').find(x => x.textContent.includes('three.js'));
const b = qq('.ej').find(x => h.compareDocumentPosition(x) & Node.DOCUMENT_POSITION_FOLLOWING);
scrollTo(0, 0);
pulsar(b.querySelector('.ej-barra button'));
await hasta(() => b.querySelector('canvas') || (b.nextElementSibling && b.nextElementSibling.querySelector && b.nextElementSibling.querySelector('canvas')), 60000);
await esperar(5000);
const c = b.querySelector('canvas') || b.nextElementSibling.querySelector('canvas');
marcoDentro(b, [b.querySelector('.ej-barra'), c, b.querySelector('.ej-salida')], {izq: 15, der: 15, arr: 1, aba: 15});
scrollTo(0, 0); await esperar(500);

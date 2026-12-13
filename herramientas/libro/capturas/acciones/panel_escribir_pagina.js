// El panel, página Escribir, modo «Sobre la página»: solo la página, con un párrafo abierto para retocarlo (doble clic)
await esperar(4000); await hasta(() => !document.body.innerText.includes('Trabajando'), 30000); await esperar(2000);
pulsar(q('.modos button[data-modo="pagina"]'));
await esperar(4000);
const d = q('#vista').contentDocument;
// un párrafo del texto (no el primero, que es la entradilla): el primero tras la segunda sección
const p = await hasta(() => [...d.querySelectorAll('h2 ~ p')].filter(x => x.querySelector('span[data-l]') && x.textContent.length > 200)[1], 20000);
if (!p) throw new Error('No encuentro un párrafo');
p.scrollIntoView({block: 'center'});
await esperar(800);
p.dispatchEvent(new MouseEvent('dblclick', {bubbles: true, cancelable: true, view: q('#vista').contentWindow}));
await esperar(1500);
marco(0, 0, innerWidth, innerHeight);

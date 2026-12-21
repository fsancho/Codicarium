// «Explícame esto» sobre la definición de la media, con la respuesta GRABADA de un modelo de verdad
// (grabadas/asistente_explica.toml, que reproduce el modelo falso: tarda lo que tardó el de verdad)
await hasta(() => q('.asis-boton'), 20000); await esperar(1500);
const def = qq('.admonition.def').find(d => /Media/.test(d.textContent));
def.scrollIntoView({block: 'center'}); await esperar(500);
const p = def.querySelector('p[data-src-line]');
const r = document.createRange(); r.selectNodeContents(p);
getSelection().removeAllRanges(); getSelection().addRange(r);
document.dispatchEvent(new MouseEvent('mouseup', {bubbles: true}));
// (el globo se prepara cuando la selección se queda quieta: hasta entonces, pulsarlo no hace nada)
pulsar(await hasta(() => !q('.asis-flotantes').hidden && q('.asis-flotantes [data-que="explicar"]:not([hidden])'), 10000));
await hasta(() => q('.asis-panel .asis-seguir'), 180000); await esperar(1500);
getSelection().removeAllRanges();
// (el panel, tan alto como para que quepan la explicación, sus fuentes y los botones para seguir: con su alto de
//  siempre, se ven desplazándose en él)
const pn = q('.asis-panel'), zona = q('.asis-panel .asis-zona');
zona.scrollTop = 0;
const fin = q('.asis-panel .asis-seguir').getBoundingClientRect().bottom - zona.getBoundingClientRect().top + 14;
pn.style.maxHeight = (pn.offsetHeight - zona.clientHeight + fin) + 'px';
await esperar(500);
marcoDe(pn, {izq: 12, der: 12, arr: 12, aba: 12});

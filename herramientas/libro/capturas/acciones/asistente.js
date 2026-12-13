// El asistente («Pregunta al libro»), sin modelo de lenguaje: la búsqueda en el códice, con un itinerario arriba
SIN_ASISTENTE = false;
await hasta(() => q('.asis-boton'), 20000); await esperar(1500);
pulsar(q('.asis-boton')); await esperar(1500);
const e = await hasta(() => q('.asis-panel input, .asis-panel textarea'), 10000);
e.value = '¿Qué necesito para entender la mediana?'; e.dispatchEvent(new Event('input', {bubbles: true}));
pulsar('Buscar', '.asis-panel button');
await esperar(4000);
marcoDe(q('.asis-panel'), {izq: 12, der: 12, arr: 12, aba: 12});

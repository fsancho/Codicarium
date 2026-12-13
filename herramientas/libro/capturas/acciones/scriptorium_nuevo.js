// El Scriptorium: el formulario de «＋ Crear un códice nuevo»
await hasta(() => q('#b-crear'), 60000); await esperar(1500);
pulsar(q('#b-crear')); await esperar(1000);
const f = q('#f-crear');
qq('input').forEach(i => { if (/[A-Za-z]:\\Users\\|\/home\/|\/Users\//.test(i.value)) i.value = i.value.replace(/^([A-Za-z]:\\Users\\|\/home\/|\/Users\/)[^\\\/]+/, '$1…'); });
f.scrollIntoView({block: 'start'}); await esperar(400);
marcoDe(f, {izq: 12, der: 12, arr: 12, aba: 12});

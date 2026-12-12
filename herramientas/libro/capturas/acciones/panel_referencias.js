// El panel, página Referencias: una referencia con su verificación
await esperar(2500); await hasta(() => !document.body.innerText.includes('Trabajando') && document.body.innerText.includes('referencias'), 30000); await esperar(1000);
marco(0, 0, innerWidth, Math.min(document.body.scrollHeight, 900));

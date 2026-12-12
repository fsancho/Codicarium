// La página de un curso: sus datos y su itinerario
await hasta(() => document.body.innerText.includes('TALLER'), 20000); await esperar(2000);
marco(0, 0, innerWidth, Math.min(document.body.scrollHeight, 1300));

// El panel, página Imágenes: el registro de créditos de una imagen
await esperar(2500); await hasta(() => document.body.innerText.includes('Origen'), 30000); await esperar(1000);
marco(0, 0, innerWidth, Math.min(document.body.scrollHeight, 900));

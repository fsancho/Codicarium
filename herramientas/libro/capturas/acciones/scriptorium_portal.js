// El Scriptorium, pestaña Portal y referencias
await esperar(5000); await hasta(() => !/Calculando|Cargando|Mirando/.test(document.body.innerText), 180000); await esperar(2000);
qq('*').forEach(e => { if (e.children.length === 0 && /[A-Za-z]:\\Users\\[^\\]+/.test(e.textContent)) e.textContent = e.textContent.replace(/([A-Za-z]:\\Users\\)[^\\]+/g, '$1…'); });
marco(0, 0, innerWidth, Math.min(document.body.scrollHeight, 900));

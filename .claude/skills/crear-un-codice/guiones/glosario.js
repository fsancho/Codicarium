// Qué palabras ha marcado el glosario en la página, con unas palabras alrededor: para ver si alguna no tiene ese sentido.
(async()=>{for(let i=0;i<40&&!document.querySelector('span.glosario');i++)await new Promise(r=>setTimeout(r,250));
return [...document.querySelectorAll('span.glosario')].map(s=>{const p=s.closest('p,li,td,div').textContent.replace(/\s+/g,' '),t=s.textContent,i=p.indexOf(t);
return t+' → '+(s.dataset.c||"")+' :: '+p.slice(Math.max(0,i-45),i+t.length+45)})})()

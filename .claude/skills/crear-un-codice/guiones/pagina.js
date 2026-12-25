(async()=>{const o={},m=document.querySelector('.md');
o.avisos=[...document.querySelectorAll('.pieza-aviso, mjx-merror')].map(e=>e.textContent.slice(0,200));
o.sinResolver=(m.innerText.match(/\[\[#?[^\]]*\]\]|\[@[^\]]*\]|\{@[^}]*\}|\$[^$\n]{1,40}\$|\*\*|:::/g)||[]).slice(0,10);
o.anchas=[...document.querySelectorAll('mjx-container[display=true]')].filter(x=>x.firstElementChild&&x.firstElementChild.getBoundingClientRect().right>x.parentElement.getBoundingClientRect().right+2).map(x=>x.previousSibling?.textContent?.slice(-60)||'?');
o.tablasAnchas=[...document.querySelectorAll('.md table')].filter(x=>x.getBoundingClientRect().right>m.getBoundingClientRect().right+2).length;
o.barras=[...document.querySelectorAll('.ej pre')].filter(x=>x.scrollWidth>x.clientWidth+2).map(x=>x.textContent.slice(0,60));
o.piezas=[...document.querySelectorAll('.pieza-grafo-info')].map(x=>x.innerText);
const ids=new Set([...document.querySelectorAll('a[name],[id]')].flatMap(e=>[e.id,e.getAttribute('name')]).filter(Boolean).map(x=>{try{return decodeURIComponent(x)}catch{return x}}));
o.malas=[];for(const a of m.querySelectorAll('a[href]')){const h=a.getAttribute('href');if(h.startsWith('#')&&h.length>1&&!ids.has(decodeURIComponent(h.slice(1))))o.malas.push(h);
 else if(/^\.\.\//.test(h)){const r=await fetch(h.split('#')[0]);if(!r.ok)o.malas.push(h)}}
o.malas=o.malas.slice(0,8);
o.alto=document.body.scrollHeight;return o})()

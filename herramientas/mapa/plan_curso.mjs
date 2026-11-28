// plan_curso.mjs — el plan de un curso y la entrada del LLM, en Node (sin navegador)
//
//     node herramientas/mapa/plan_curso.mjs "o=mdp.q_learning,reduccion.tsne"
//
// Carga los mismos ficheros que Mapa/curso.html (conceptos.js, secciones.js, itinerario.js y
// plan_curso.js) y escribe en la salida un JSON con { clave, entrada, piezas }: la clave del
// itinerario (con la que se guarda su pegamento), la entrada estructurada para el LLM y cuántas
// secciones tiene el curso. Lo usa herramientas/mapa/pegamento.jl.
import { readFileSync } from 'node:fs';
import path from 'node:path';
import vm from 'node:vm';
import { fileURLToPath } from 'node:url';

const MAPA = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..', 'Mapa');
const contexto = { console, URLSearchParams };
contexto.window = contexto;
contexto.globalThis = contexto;
vm.createContext(contexto);
for (const f of ['conceptos.js', 'secciones.js', 'itinerario.js', 'plan_curso.js']) {
    vm.runInContext(readFileSync(path.join(MAPA, f), 'utf8'), contexto, { filename: f });
}
// --resumidos-catalogo: los conceptos que los itinerarios del catálogo (Mapa/itinerarios.json) recuerdan EN RESUMEN
// (los que necesitan resumen de nivel 2: herramientas/mapa/resumenes.jl), sin repetir
if (process.argv[2] === '--resumidos-catalogo') {
    const catalogo = JSON.parse(readFileSync(path.join(MAPA, 'itinerarios.json'), 'utf8')).itinerarios;
    const ids = new Set();
    for (const it of catalogo) {
        const plan = contexto.PlanCurso.planificar(contexto.MAPA_DATOS, contexto.MAPA_SECCIONES, contexto.Itinerario.leerEnlace(it.enlace));
        plan.piezas.forEach(p => p.antes.forEach(id => ids.add(id)));
        plan.resumenFinal.forEach(id => ids.add(id));
    }
    process.stdout.write(JSON.stringify([...ids]));
    process.exit(0);
}
const enlace = (process.argv[2] || '').replace(/^#/, '');
const pedido = contexto.Itinerario.leerEnlace(enlace);
const plan = contexto.PlanCurso.planificar(contexto.MAPA_DATOS, contexto.MAPA_SECCIONES, pedido);
if (!plan.objetivos.length) { console.error('Ningún objetivo válido en «' + enlace + '»'); process.exit(1); }
const entrada = contexto.PlanCurso.entradaLLM(contexto.MAPA_DATOS, plan);
process.stdout.write(JSON.stringify({ clave: plan.clave, piezas: plan.piezas.length, entrada }, null, 1));

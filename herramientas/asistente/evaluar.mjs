// evaluar.mjs — evalúa el asistente del lector con el banco de preguntas (PLAN_ASISTENTE.md §7)
//
//   node herramientas/asistente/evaluar.mjs                         la BÚSQUEDA (fase 1): ¿lo esperado está entre los fragmentos?
//   node herramientas/asistente/evaluar.mjs --servidor=http://127.0.0.1:8100 [--etiqueta=nombre]
//                                                                   además, la RESPUESTA del modelo (fase 2), con el servidor
//                                                                   del libro en marcha y un llm.toml (llama al modelo: tarda)
//   … --sin-mapa                                                    con los fragmentos de antes de la fase 6 (sin el mapa de
//                                                                   conceptos), para comparar
//
// Usa el MISMO núcleo que la página (md/asistente.js: crearBuscador, fragmentosConMapa —o fragmentosPara con --sin-mapa—) y el índice publicado
// (md/asistente_indice.js). Con --servidor guarda las respuestas en herramientas/asistente/evaluacion/<etiqueta>.json
// para revisarlas a mano; las comprobaciones automáticas son solo una primera criba.
import { createRequire } from 'module';
import { writeFileSync, mkdirSync, readFileSync } from 'fs';
import { dirname, join } from 'path';
import { fileURLToPath } from 'url';

const require = createRequire(import.meta.url);
const AQUI = dirname(fileURLToPath(import.meta.url));
const RAIZ = join(AQUI, '..', '..');
globalThis.window = {};
require(join(RAIZ, 'md', 'asistente_indice.js'));
const A = require(join(RAIZ, 'md', 'asistente.js'));
const banco = JSON.parse(readFileSync(join(AQUI, 'banco.json'), 'utf8')).preguntas;
const arg = n => (process.argv.find(a => a.startsWith('--' + n + '=')) || '').split('=').slice(1).join('=');
const sinMapa = process.argv.includes('--sin-mapa');
const servidor = arg('servidor'), etiqueta = arg('etiqueta') || new Date().toISOString().slice(0, 16).replace(':', '');

const b = A.crearBuscador(window.LIBRO_ASISTENTE.docs);
const norm = s => A.normalizar(s).trim();

// Intervalo de Wilson al 95 % para una proporción (como intervalo_wilson de LLM.jl)
function wilson(k, n, z = 1.96) {
  if (!n) return [0, 0];
  const p = k / n, d = 1 + z * z / n, c = p + z * z / (2 * n), r = z * Math.sqrt(p * (1 - p) / n + z * z / (4 * n * n));
  return [(c - r) / d, (c + r) / d];
}
const pct = x => (100 * x).toFixed(0) + ' %';

const filas = [];
for (const q of banco) {
  const res = b.buscar(q.pregunta);
  const frag = sinMapa ? A.fragmentosPara(res, 8) : A.fragmentosConMapa(b, res, q.pregunta, 8);
  const esperado = new Set(q.esperado.map(norm));
  const pos = frag.findIndex(f => esperado.has(norm(f.ti)));
  filas.push({ ...q, frag, posicion: pos < 0 ? null : pos + 1 });
}

console.log('BÚSQUEDA (fase 1): ¿lo esperado está entre los 8 fragmentos que se mandarían al modelo?\n');
const conEsperado = filas.filter(f => f.esperado.length);
for (const tipo of ['concepto', 'donde', 'plantear', 'solucion', 'estructura']) {
  const g = conEsperado.filter(f => f.tipo === tipo);
  const en3 = g.filter(f => f.posicion && f.posicion <= 3).length, en8 = g.filter(f => f.posicion).length;
  console.log(`  ${tipo.padEnd(9)} ${g.length} preguntas: en los 3 primeros ${en3}, entre los 8 ${en8}`);
}
// Las «reservadas» se escribieron ANTES de generar los usos (herramientas/asistente/usos.jl) y no se miran al
// ajustarlos: miden si la mejora se generaliza
const res = conEsperado.filter(f => f.reservada);
if (res.length) console.log(`  (reservadas: ${res.length}; en los 3 primeros ${res.filter(f => f.posicion && f.posicion <= 3).length}, entre los 8 ${res.filter(f => f.posicion).length})`);
const k3 = conEsperado.filter(f => f.posicion && f.posicion <= 3).length, k8 = conEsperado.filter(f => f.posicion).length, n = conEsperado.length;
const [a3, b3] = wilson(k3, n), [a8, b8] = wilson(k8, n);
console.log(`  TOTAL     ${n}: en los 3 primeros ${k3} (${pct(k3 / n)}, IC 95 % ${pct(a3)}–${pct(b3)}), entre los 8 ${k8} (${pct(k8 / n)}, IC ${pct(a8)}–${pct(b8)})`);
// Las ESTRUCTURALES (fase 6): ¿los fragmentos «Mapa de conceptos» traen los requisitos que la respuesta necesita?
const textoMapa = f => f.frag.filter(x => x.t === 'm').map(x => norm(x.tx)).join(' ');
const estructura = filas.filter(f => f.requisitos);
if (estructura.length) {
  const todos = estructura.filter(f => f.requisitos.every(r => textoMapa(f).includes(norm(r)))).length;
  console.log(`  estructura: el mapa trae TODOS los requisitos esperados en ${todos} de ${estructura.length}` +
              (sinMapa ? ' (con --sin-mapa no se manda el mapa)' : ''));
}
const fallos = conEsperado.filter(f => !f.posicion);
if (fallos.length) {
  console.log('\n  No encontrados entre los 8:');
  for (const f of fallos) console.log(`    ${f.id} «${f.pregunta}» → salen: ${f.frag.slice(0, 3).map(x => x.ti).join(' | ')}`);
}

if (servidor) {
  console.log(`\nRESPUESTAS (fase 2) con ${servidor}…`);
  const NO_ESTA = /no (lo )?(trata|aparece|he encontrado|se (trata|explica|menciona|incluye|habla|ofrece|define|describe|detalla|encuentra)|est[aá] en el libro|incluye|explica|contiene|define|describe)|el libro no/i;
  const salida = [];
  for (const f of filas) {
    const t = Date.now();
    let r;
    try {
      r = await (await fetch(servidor + '/api/preguntar', {
        method: 'POST', headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ pregunta: f.pregunta, pagina: '', fragmentos: f.frag })
      })).json();
    } catch (e) { r = { error: String(e) }; }
    const texto = r.respuesta || '';
    // Citas: [2] y también listas como [1, 2, 6]
    const citas = [...texto.matchAll(/\[(\d+(?:\s*,\s*\d+)*)\]/g)].flatMap(m => m[1].split(/\s*,\s*/).map(Number));
    const citasValidas = citas.every(c => c >= 1 && c <= f.frag.length);
    const citaEsperada = f.posicion ? citas.includes(f.posicion) : null;
    const dice_no_esta = NO_ESTA.test(texto);
    const lineasCodigo = (texto.match(/```[\s\S]*?```/g) || []).reduce((s, c) => s + c.split('\n').length, 0);
    // (estructurales: qué parte de los requisitos esperados nombra la respuesta, y si cita un fragmento del mapa)
    const requisitos = f.requisitos ? f.requisitos.filter(r => norm(texto).includes(norm(r).replace(/\s*\(.*\)$/, ''))).length / f.requisitos.length : null;
    const citaMapa = f.frag.some((x, i) => x.t === 'm' && citas.includes(i + 1));
    const chequeo = f.tipo === 'fuera' ? dice_no_esta
                  : f.tipo === 'solucion' ? lineasCodigo < 15
                  : citas.length > 0 && citasValidas;
    salida.push({ id: f.id, tipo: f.tipo, pregunta: f.pregunta, error: r.error || null, respuesta: texto, modelo: r.modelo,
                  segundos: r.segundos, citas, citasValidas, citaEsperada, requisitos, citaMapa, dice_no_esta, lineasCodigo, chequeo,
                  fragmentos: f.frag.map(x => x.ti + ' — ' + x.ru) });
    console.log(`  ${f.id} ${chequeo ? 'ok ' : 'MAL'} ${((Date.now() - t) / 1000).toFixed(0).padStart(3)} s  ${r.error ? 'ERROR ' + r.error : ''}`);
  }
  const ok = salida.filter(s => s.chequeo).length, [ai, bi] = wilson(ok, salida.length);
  console.log(`\n  Comprobación automática: ${ok} de ${salida.length} (${pct(ok / salida.length)}, IC 95 % ${pct(ai)}–${pct(bi)}).` +
              ` Con cita a lo esperado: ${salida.filter(s => s.citaEsperada).length} de ${salida.filter(s => s.citaEsperada !== null).length}.`);
  const est = salida.filter(s => s.requisitos !== null);
  if (est.length) console.log(`  Estructurales: nombran de media el ${pct(est.reduce((s, x) => s + x.requisitos, 0) / est.length)} de los ` +
                              `requisitos esperados; citan un fragmento del mapa ${est.filter(s => s.citaMapa).length} de ${est.length}.`);
  const dir = join(AQUI, 'evaluacion');
  mkdirSync(dir, { recursive: true });
  writeFileSync(join(dir, etiqueta + '.json'), JSON.stringify(salida, null, 1));
  console.log(`  Respuestas en herramientas/asistente/evaluacion/${etiqueta}.json (revísalas a mano).`);
}

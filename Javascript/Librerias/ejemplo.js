/**
 * ejemplo.js — la librería de JavaScript del libro de ejemplo
 *
 * La versión en JavaScript de Ejemplo.jl. Las librerías de JavaScript del libro
 * están en esta carpeta ([codigo.javascript] librerias de libro.toml) y un bloque
 * las carga con cargar:
 *
 *     cargar("ejemplo.js")
 *     sumaHasta(10)
 *     media([2, 4, 9])
 *
 * Cada función lleva su comentario JSDoc (el que empieza por /**): de ahí la ayuda
 * emergente de las páginas (tarea «Regenerar el índice de la ayuda emergente»).
 */

/**
 * La suma de los `n` primeros números naturales, sumándolos uno a uno (y no con
 * la fórmula n(n+1)/2: así se ve el algoritmo).
 * @param {number} n - cuántos números se suman
 * @returns {number} la suma
 */
function sumaHasta(n) {
  let total = 0;
  for (let i = 1; i <= n; i++) total += i;
  return total;
}

/**
 * La media aritmética de los números `xs`: su suma dividida entre cuántos hay.
 * @param {number[]} xs - los números
 * @returns {number}
 */
const media = (xs) => {
  let total = 0;
  for (const x of xs) total += x;
  return total / xs.length;
};

// (en Node, para las prácticas: const {sumaHasta, media} = require("../../Librerias/ejemplo.js"))
if (typeof module !== "undefined" && module.exports) module.exports = {sumaHasta, media};

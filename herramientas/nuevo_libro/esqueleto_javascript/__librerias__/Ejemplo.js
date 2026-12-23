/*
Ejemplo.js — una librería de ejemplo

Las librerías del libro están en esta carpeta y se cargan con `cargar` (desde una página, sin ruta) o con `require`
(desde una práctica, con Node, con la ruta relativa):

    cargar("Ejemplo.js")
    suma_hasta(10)

Cada función lleva su comentario JSDoc: de ahí sale la ayuda emergente de las páginas (tarea «Regenerar el índice de
la ayuda emergente»).
*/

/**
 * La suma de los `n` primeros números naturales, sumándolos uno a uno (y no con la fórmula n(n+1)/2: así se ve el
 * algoritmo).
 * @param {number} n - hasta qué número
 * @returns {number} 1 + 2 + … + n
 */
function suma_hasta(n) {
  let total = 0;
  for (let i = 1; i <= n; i++) {
    total += i;
  }
  return total;
}

// (para las prácticas, con Node)
if (typeof module !== "undefined") module.exports = { suma_hasta };

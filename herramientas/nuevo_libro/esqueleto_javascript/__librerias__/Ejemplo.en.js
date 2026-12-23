/*
Ejemplo.js — an example library

The book's libraries live in this folder and are loaded with `load` (from a page, with no path) or with `require`
(from an exercise script, with Node, with the relative path):

    load("Ejemplo.js")
    suma_hasta(10)

Each function has its JSDoc comment: the pages' tooltip help comes from there (task «Regenerate the tooltip help
index»).
*/

/**
 * The sum of the first `n` natural numbers, adding them one by one (and not with the formula n(n+1)/2: this way the
 * algorithm is visible).
 * @param {number} n - up to which number
 * @returns {number} 1 + 2 + … + n
 */
function suma_hasta(n) {
  let total = 0;
  for (let i = 1; i <= n; i++) {
    total += i;
  }
  return total;
}

// (for the exercise scripts, with Node)
if (typeof module !== "undefined") module.exports = { suma_hasta };

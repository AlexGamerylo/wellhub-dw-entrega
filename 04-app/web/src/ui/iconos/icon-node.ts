/**
 * Un ícono del kit como árbol de elementos SVG: `[etiqueta, atributos, hijos?]`. Lo generan
 * `scripts/generar-iconos.mjs` desde `docs/04-diseno/sistema-p4p/kit/iconos/` y lo dibuja `Icon`.
 */
export type IconElement =
  | readonly [tag: string, attrs: Readonly<Record<string, string>>]
  | readonly [tag: string, attrs: Readonly<Record<string, string>>, children: IconNode];

export type IconNode = readonly IconElement[];

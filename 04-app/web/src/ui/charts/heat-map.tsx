import { cn } from '../cn.ts';

/** Una celda del mapa: la fila (p. ej. el día), la columna (la hora) y cuánto hubo. */
export interface HeatMapCell {
  row: number;
  column: number;
  value: number;
}

/** Los seis niveles del kit (C-GRA-06), de menos a más: fondo y texto que se leen sobre él. */
const LEVELS = [
  'bg-superficie text-secundario',
  'bg-dato-gris-7 text-dato-gris-1',
  'bg-dato-gris-6 text-dato-gris-1',
  'bg-dato-gris-5 text-dato-gris-1',
  'bg-dato-gris-3 text-dato-gris-7',
  'bg-dato-gris-2 text-dato-gris-7',
  'bg-dato-gris-1 text-dato-gris-7',
] as const;

/** El nivel de un valor (0 = sin datos; 1 a 6 según su parte del máximo). */
export function heatLevel(value: number, highest: number): number {
  if (value <= 0 || highest <= 0) return 0;
  return Math.min(6, Math.max(1, Math.ceil((value / highest) * 6)));
}

/**
 * Mapa de calor (kit: graficos.html, C-GRA-06): filas por columnas con la intensidad en grises
 * (`dato-gris-1…7`) y el número escrito en cada celda que tiene algo, para que no dependa del
 * color. Es una tabla de verdad: el lector de pantalla la recorre con sus encabezados. En el
 * teléfono se desplaza a lo ancho dentro de su caja, sin mover la página.
 *
 * - `rows` y `columns`: los rótulos, en orden («lu», «ma»…; «8», «9»…).
 * - `rowLabels`: el nombre largo de cada fila para el lector («lunes»).
 * - `caption`: qué cuenta la tabla («Sellos por día y hora, últimos 30 días»).
 */
export function HeatMap({
  cells,
  rows,
  rowLabels,
  columns,
  caption,
  columnUnit = '',
  format = (value) => value.toLocaleString('es-EC'),
  className,
}: {
  cells: readonly HeatMapCell[];
  rows: readonly string[];
  rowLabels?: readonly string[];
  columns: readonly (string | number)[];
  caption: string;
  /** Lo que se añade al rótulo de la columna para el lector («h» → «8 h»). */
  columnUnit?: string;
  format?: (value: number) => string;
  className?: string;
}) {
  const values = new Map(cells.map((cell) => [`${cell.row}:${cell.column}`, cell.value]));
  const highest = Math.max(0, ...cells.map((cell) => cell.value));
  return (
    // El mapa ancho (24 horas) se desplaza dentro de su caja y no estira la página en el teléfono:
    // `min-w-0` en la rejilla y `relative` en la caja, para que los textos `sr-only` (absolutos) de
    // las celdas queden dentro. La caja se alcanza con el teclado (axe, scrollable-region-focusable).
    <div className={cn('grid min-w-0 gap-3', className)}>
      <div
        className="relative max-w-full min-w-0 overflow-x-auto rounded-sm focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-foco"
        role="region"
        aria-label={caption}
        tabIndex={0}
      >
        <table className="border-separate border-spacing-0.5 text-xs tabular-nums">
          <caption className="sr-only">{caption}</caption>
          <thead>
            <tr>
              <td />
              {columns.map((column) => (
                <th
                  key={column}
                  scope="col"
                  className="min-w-8 px-0.5 pb-1 text-center font-normal text-secundario"
                >
                  {column}
                  {columnUnit ? <span className="sr-only"> {columnUnit}</span> : null}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {rows.map((row, rowIndex) => (
              <tr key={row}>
                <th
                  scope="row"
                  className="pr-2 text-left font-semibold whitespace-nowrap text-secundario"
                >
                  <span aria-hidden={rowLabels ? true : undefined}>{row}</span>
                  {rowLabels ? <span className="sr-only">{rowLabels[rowIndex]}</span> : null}
                </th>
                {columns.map((_column, columnIndex) => {
                  const value = values.get(`${rowIndex}:${columnIndex}`) ?? 0;
                  return (
                    <td
                      key={columnIndex}
                      className={cn(
                        'h-8 min-w-8 rounded-sm text-center',
                        LEVELS[heatLevel(value, highest)],
                      )}
                    >
                      {value > 0 ? format(value) : <span className="sr-only">0</span>}
                    </td>
                  );
                })}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
      <p aria-hidden="true" className="flex items-center gap-1.5 text-xs text-secundario">
        Menos
        {LEVELS.slice(1).map((level) => (
          <span key={level} className={cn('size-3.5 rounded-sm', level)} />
        ))}
        Más
      </p>
    </div>
  );
}

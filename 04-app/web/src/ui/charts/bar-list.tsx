import type { ReactNode } from 'react';
import { cn } from '../cn.ts';

/** Una fila de la gráfica: su nombre, su valor y, si hay, el del periodo anterior. */
export interface BarListItem {
  /** Clave estable (p. ej. el canal). */
  id: string;
  label: string;
  value: number;
  /** El valor del periodo anterior: se dibuja como una marca fina sobre la barra. */
  previous?: number | null;
  /** Lo que va junto al valor («38 %», «12 no llegaron»). */
  note?: ReactNode;
}

const BAR_HEIGHT = 18;
const END_RADIUS = 5;

/**
 * Una barra en SVG propio (EC-5b §2, regla 6): 18 px de alto, el extremo de datos redondeado de
 * 5 px y el origen recto, sobre su pista (`hundido`). La marca del periodo anterior es una raya
 * fina en `estructura`. Las medidas van en porcentaje: el SVG ocupa el ancho que le den.
 */
export function ChartBar({
  share,
  previousShare = null,
}: {
  /** De 0 a 1: la parte de la barra más larga. */
  share: number;
  previousShare?: number | null;
}) {
  const width = `${share * 100}%`;
  return (
    <svg aria-hidden="true" width="100%" height={BAR_HEIGHT} className="block overflow-visible">
      <rect width="100%" height={BAR_HEIGHT} className="fill-hundido" />
      {share > 0 ? (
        <>
          <rect width={width} height={BAR_HEIGHT} rx={END_RADIUS} className="fill-grafico-1" />
          {/* Tapa las esquinas del origen: solo el extremo de datos va redondeado. */}
          <rect width={`${(share * 100) / 2}%`} height={BAR_HEIGHT} className="fill-grafico-1" />
        </>
      ) : null}
      {previousShare !== null ? (
        <rect
          x={`${previousShare * 100}%`}
          y={-3}
          width={3}
          height={BAR_HEIGHT + 6}
          transform="translate(-1.5 0)"
          className="fill-estructura"
        />
      ) : null}
    </svg>
  );
}

/**
 * Barras horizontales ordenadas, con la etiqueta junto a cada barra (EC-5b §2; ficha en
 * `manual/componentes/graficas.md`). Un solo color de datos; la comparación con el periodo
 * anterior, como marca fina con su leyenda. En el teléfono la barra va en su propia línea, debajo
 * del nombre y el valor. La lista es el equivalente accesible: cada fila dice su nombre y su valor
 * con texto; el dibujo es decorativo.
 *
 * - `label`: lo que cuentan las barras, para el lector de pantalla («Personas nuevas por canal»).
 * - `previousLabel`: la leyenda de la marca («El mes anterior»); sin ella no se dibuja leyenda.
 * - `format`: cómo se escribe un valor (por defecto, el número con separador de miles).
 */
export function BarList({
  items,
  label,
  previousLabel,
  format = (value) => value.toLocaleString('es-EC'),
  onSelect,
  selectHint,
  className,
}: {
  items: readonly BarListItem[];
  label: string;
  previousLabel?: string;
  format?: (value: number) => string;
  /** Drill-down: cada nombre es un botón que baja un nivel (o filtra por esa fila). */
  onSelect?: (id: string) => void;
  /** Lo que hace el botón, para el lector de pantalla («Ver por trimestre»). */
  selectHint?: string;
  className?: string;
}) {
  const highest = Math.max(1, ...items.flatMap((item) => [item.value, item.previous ?? 0]));
  const hasPrevious = items.some((item) => item.previous !== undefined && item.previous !== null);
  return (
    <div className={cn('grid gap-3', className)}>
      <ul aria-label={label} className="grid gap-3">
        {items.map((item) => {
          const previous = item.previous ?? null;
          return (
            <li
              key={item.id}
              className="grid grid-cols-[minmax(0,1fr)_auto] items-center gap-x-3 gap-y-1 sm:grid-cols-[minmax(8rem,14rem)_minmax(0,1fr)_minmax(5rem,auto)]"
            >
              {onSelect ? (
                <button
                  type="button"
                  onClick={() => onSelect(item.id)}
                  className="min-w-0 cursor-pointer justify-self-start text-left font-semibold break-words text-accion underline decoration-enlace-subrayado underline-offset-[0.15em] hover:decoration-current"
                >
                  {item.label}
                  {selectHint ? <span className="sr-only">. {selectHint}</span> : null}
                </button>
              ) : (
                <span className="min-w-0 font-semibold break-words">{item.label}</span>
              )}
              <span className="col-span-2 row-start-2 sm:col-span-1 sm:col-start-2 sm:row-start-1">
                <ChartBar
                  share={item.value / highest}
                  previousShare={previous === null ? null : previous / highest}
                />
              </span>
              <span className="text-right text-sm sm:col-start-3 sm:row-start-1">
                <b className="text-base tabular-nums">{format(item.value)}</b>
                {item.note ? <span className="text-secundario"> · {item.note}</span> : null}
                {previous !== null && previousLabel ? (
                  <span className="sr-only">
                    {' '}
                    ({previousLabel}: {format(previous)})
                  </span>
                ) : null}
              </span>
            </li>
          );
        })}
      </ul>
      {hasPrevious && previousLabel ? (
        <p aria-hidden="true" className="flex items-center gap-2 text-xs text-secundario">
          <svg width={3} height={14} className="block">
            <rect width={3} height={14} className="fill-estructura" />
          </svg>
          {previousLabel}
        </p>
      ) : null}
    </div>
  );
}

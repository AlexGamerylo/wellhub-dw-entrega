import { cn } from '../cn.ts';
import { BarList } from './bar-list.tsx';
import { donutSlices } from './scale.ts';

/** Colores de las porciones, en orden (kit: series 1, 2, 4, 5 y 6). */
const SLICE_FILL = [
  'fill-grafico-1',
  'fill-grafico-2',
  'fill-grafico-4',
  'fill-grafico-5',
  'fill-grafico-6',
] as const;
const SLICE_BG = ['bg-grafico-1', 'bg-grafico-2', 'bg-grafico-4', 'bg-grafico-5', 'bg-grafico-6'];

export interface DonutItem {
  label: string;
  value: number;
}

const CENTER = 110;
const RADIUS = 70;
const THICKNESS = 28;
/** Separación entre porciones, en el borde exterior. */
const GAP = 3;

function point(radius: number, angle: number) {
  return [CENTER + radius * Math.sin(angle), CENTER - radius * Math.cos(angle)] as const;
}

/** El trazo de una porción del anillo, de `start` a `end` (radianes desde las 12). */
function arcPath(start: number, end: number): string {
  const outer = RADIUS + THICKNESS / 2;
  const inner = RADIUS - THICKNESS / 2;
  const trim = end - start > (GAP / outer) * 2 ? GAP / outer / 2 : 0;
  const [a, b] = [start + trim, end - trim];
  const large = b - a > Math.PI ? 1 : 0;
  const [x1, y1] = point(outer, a);
  const [x2, y2] = point(outer, b);
  const [x3, y3] = point(inner, b);
  const [x4, y4] = point(inner, a);
  const f = (n: number) => n.toFixed(2);
  return `M${f(x1)} ${f(y1)}A${outer} ${outer} 0 ${large} 1 ${f(x2)} ${f(y2)}L${f(x3)} ${f(y3)}A${inner} ${inner} 0 ${large} 0 ${f(x4)} ${f(y4)}Z`;
}

/**
 * Dona (kit: graficos.html, F27): partes de un total, hasta 5. Cada porción lleva su número junto
 * al anillo y en la leyenda («1 Efectivo $ 2.116 · 46 %»), así que el color nunca va solo. En el
 * centro, el total. Con más de 5 partes se dibuja como barras en % del total. Va dentro de
 * `ChartFrame`, que trae la frase y la tabla.
 */
export function DonutChart({
  items,
  label,
  total,
  totalLabel,
  format = (value) => String(value),
  className,
}: {
  items: readonly DonutItem[];
  /** Qué reparte, para el lector de pantalla («Cobros por forma de pago»). */
  label: string;
  /** El total escrito en el centro («$ 4.616»); por defecto, la suma con `format`. */
  total?: string;
  /** Debajo del total («cobrado»). */
  totalLabel?: string;
  format?: (value: number) => string;
  className?: string;
}) {
  const slices = donutSlices(items.map((item) => item.value));
  const sum = items.reduce((acc, item) => acc + Math.max(0, item.value), 0);

  if (items.length > 5) {
    return (
      <BarList
        label={label}
        className={className}
        items={items.map((item, index) => ({
          id: `${index}`,
          label: item.label,
          value: item.value,
          note: `${slices[index]?.percent ?? 0} %`,
        }))}
      />
    );
  }

  const description = items
    .map((item, index) => `${item.label}: ${format(item.value)}, ${slices[index]?.percent ?? 0} %`)
    .join('; ');

  return (
    <div className={cn('flex flex-wrap items-center gap-x-8 gap-y-4', className)}>
      <svg
        viewBox="0 0 220 220"
        role="img"
        aria-label={`${label}. ${description}.`}
        className="w-full max-w-55 flex-none"
      >
        {slices.length === 0 ? (
          <circle
            cx={CENTER}
            cy={CENTER}
            r={RADIUS}
            strokeWidth={THICKNESS}
            className="fill-none stroke-hundido"
          />
        ) : (
          slices.map((slice, index) => {
            const [x, y] = point(RADIUS + THICKNESS / 2 + 13, (slice.start + slice.end) / 2);
            return (
              <g key={index}>
                <path d={arcPath(slice.start, slice.end)} className={SLICE_FILL[index]} />
                {slice.percent >= 4 ? (
                  <text
                    x={x}
                    y={y}
                    textAnchor="middle"
                    dominantBaseline="central"
                    className="fill-texto text-xs font-semibold"
                  >
                    {index + 1}
                  </text>
                ) : null}
              </g>
            );
          })
        )}
        <text
          x={CENTER}
          y={totalLabel ? CENTER - 6 : CENTER}
          textAnchor="middle"
          dominantBaseline="central"
          className="fill-texto text-xl font-semibold tabular-nums"
        >
          {total ?? format(sum)}
        </text>
        {totalLabel ? (
          <text
            x={CENTER}
            y={CENTER + 16}
            textAnchor="middle"
            dominantBaseline="central"
            className="fill-secundario text-xs"
          >
            {totalLabel}
          </text>
        ) : null}
      </svg>
      <ol aria-hidden="true" className="grid min-w-0 gap-2 text-sm">
        {items.map((item, index) => (
          <li key={index} className="flex items-center gap-2.5">
            <span
              aria-hidden="true"
              className={cn('size-3.5 flex-none rounded-xs', SLICE_BG[index])}
            />
            <span className="w-4 flex-none font-semibold tabular-nums">{index + 1}</span>
            <span className="min-w-0">{item.label}</span>
            <span className="ml-auto pl-3 font-semibold whitespace-nowrap tabular-nums">
              {format(item.value)} · {slices[index]?.percent ?? 0} %
            </span>
          </li>
        ))}
      </ol>
    </div>
  );
}

import { cn } from '../cn.ts';
import { niceTicks } from './scale.ts';

export interface BarChartItem {
  /** Rótulo corto bajo la barra («Sáb»). */
  label: string;
  /** Nombre completo para el lector de pantalla («Sábado 8 de noviembre»). */
  fullLabel?: string;
  value: number;
}

const WIDTH = 480;
const HEIGHT = 240;
const LEFT = 64; // cabe «$1,5 M» o «30 mil» en el eje
const RIGHT = 8;
const TOP = 20;
const BOTTOM = 28;

/**
 * Barras verticales (kit: graficos.html, «Barras»): el eje empieza siempre en 0, con 3 a 5 marcas
 * y una rejilla suave. Cada barra escribe su valor encima, así que se lee sin el eje. Hasta unas 12
 * barras; con nombres largos, mejor `BarList`. Va dentro de `ChartFrame`.
 */
export function BarChart({
  items,
  label,
  format = (value) => String(value),
  className,
}: {
  items: readonly BarChartItem[];
  /** Qué cuentan las barras («Sellos por día»). */
  label: string;
  /** Cómo se escribe un valor («$ 1,2 mil»). Lo usan el eje y los valores. */
  format?: (value: number) => string;
  className?: string;
}) {
  const ticks = niceTicks(Math.max(0, ...items.map((item) => item.value)));
  const top = ticks.at(-1) ?? 1;
  const plotHeight = HEIGHT - TOP - BOTTOM;
  const slot = (WIDTH - LEFT - RIGHT) / Math.max(1, items.length);
  const barWidth = Math.min(40, slot * 0.6);
  const y = (value: number) => TOP + plotHeight - (Math.max(0, value) / top) * plotHeight;
  const description = items
    .map((item) => `${item.fullLabel ?? item.label}: ${format(item.value)}`)
    .join('; ');

  // El dibujo no baja de 480 px, para que los rótulos se lean: si no cabe, se desliza a lo ancho.
  return (
    <div
      // Si se desliza, también con el teclado (WCAG 2.1.1).
      role="group"
      aria-label={`${label}. Se desliza a lo ancho.`}
      tabIndex={0}
      className={cn(
        'overflow-x-auto rounded-control focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-foco',
        className,
      )}
    >
      <svg
        viewBox={`0 0 ${WIDTH} ${HEIGHT}`}
        role="img"
        aria-label={`${label}. ${description}.`}
        className="block w-full max-w-180 min-w-120 overflow-visible"
      >
        {ticks.map((tick) => (
          <g key={tick}>
            <line
              x1={LEFT}
              x2={WIDTH - RIGHT}
              y1={y(tick)}
              y2={y(tick)}
              className={tick === 0 ? 'stroke-borde-fuerte' : 'stroke-borde'}
            />
            <text
              x={LEFT - 8}
              y={y(tick)}
              textAnchor="end"
              dominantBaseline="central"
              className="fill-secundario text-xs tabular-nums"
            >
              {format(tick)}
            </text>
          </g>
        ))}
        {items.map((item, index) => {
          const x = LEFT + slot * index + (slot - barWidth) / 2;
          const barTop = y(item.value);
          const height = TOP + plotHeight - barTop;
          return (
            <g key={`${item.label}-${index}`}>
              {height > 0 ? (
                <path
                  d={`M${x} ${TOP + plotHeight}V${barTop + 3}q0 -3 3 -3h${barWidth - 6}q3 0 3 3V${TOP + plotHeight}Z`}
                  className="fill-grafico-1"
                />
              ) : null}
              <text
                x={x + barWidth / 2}
                y={barTop - 6}
                textAnchor="middle"
                className="fill-texto text-xs font-semibold tabular-nums"
              >
                {format(item.value)}
              </text>
              <text
                x={x + barWidth / 2}
                y={HEIGHT - 8}
                textAnchor="middle"
                className="fill-secundario text-xs"
              >
                {item.label}
              </text>
            </g>
          );
        })}
      </svg>
    </div>
  );
}

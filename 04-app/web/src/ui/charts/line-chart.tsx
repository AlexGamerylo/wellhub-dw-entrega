import { cn } from '../cn.ts';
import { niceTicks } from './scale.ts';

/** Un punto del eje (una semana, un mes): su rótulo corto y, si hace falta, el dicho completo. */
export interface LineChartPoint {
  /** Rótulo corto bajo el punto («12 oct»). */
  label: string;
  /** Nombre completo para el lector de pantalla («Semana del 12 de octubre»). */
  fullLabel?: string;
}

/** Una línea: su nombre y un valor por cada punto del eje (mismo orden y largo). */
export interface LineChartSeries {
  id: string;
  label: string;
  values: readonly number[];
}

const WIDTH = 480;
const HEIGHT = 240;
const LEFT = 64; // cabe «$1,5 M» o «30 mil» en el eje
const RIGHT = 16;
const TOP = 20;
const BOTTOM = 40;
/** Cada línea se distingue por color y por trazo (la segunda, con rayas): nunca solo por color. */
const STROKES = [
  { line: 'stroke-grafico-1', dot: 'fill-grafico-1', dash: undefined },
  { line: 'stroke-grafico-2', dot: 'fill-grafico-2', dash: '6 4' },
] as const;

/**
 * Líneas por periodo (kit: graficos.html, «Líneas»; ola 2, Reseñas): una o dos series sobre los
 * mismos puntos del eje (por semana, por mes). El eje empieza siempre en 0, con 3 a 5 marcas y una
 * rejilla suave; cada punto lleva su marca y, con una sola serie, su valor encima. El dibujo es
 * decorativo: el texto alternativo dice cada valor y, a su lado, el `ChartFrame` trae la tabla.
 * Va dentro de `ChartFrame`.
 */
export function LineChart({
  points,
  series,
  label,
  format = (value) => String(value),
  className,
}: {
  points: readonly LineChartPoint[];
  /** Una o dos series (con más, se leen mal: usa una tabla). */
  series: readonly LineChartSeries[];
  /** Qué cuentan las líneas («Peticiones por semana»). */
  label: string;
  format?: (value: number) => string;
  className?: string;
}) {
  const shown = series.slice(0, 2);
  const ticks = niceTicks(Math.max(0, ...shown.flatMap((line) => line.values)));
  const top = ticks.at(-1) ?? 1;
  const plotHeight = HEIGHT - TOP - BOTTOM;
  const plotWidth = WIDTH - LEFT - RIGHT;
  const x = (index: number) =>
    points.length <= 1 ? LEFT + plotWidth / 2 : LEFT + (plotWidth * index) / (points.length - 1);
  const y = (value: number) => TOP + plotHeight - (Math.max(0, value) / top) * plotHeight;
  const description = shown
    .map(
      (line) =>
        `${line.label}: ${points
          .map(
            (point, index) =>
              `${point.fullLabel ?? point.label} ${format(line.values[index] ?? 0)}`,
          )
          .join(', ')}`,
    )
    .join('. ');
  // Con más de 6 puntos, las marcas del eje se alternan para que no se pisen.
  const every = points.length > 6 ? 2 : 1;

  return (
    <div className={cn('grid gap-2', className)}>
      <ul aria-hidden="true" className="flex flex-wrap gap-x-4 gap-y-1 text-sm">
        {shown.map((line, index) => (
          <li key={line.id} className="inline-flex items-center gap-2">
            <svg width="24" height="8" viewBox="0 0 24 8" className="flex-none">
              <line
                x1="0"
                x2="24"
                y1="4"
                y2="4"
                strokeWidth="2.5"
                strokeDasharray={STROKES[index]?.dash}
                className={STROKES[index]?.line}
              />
            </svg>
            {line.label}
          </li>
        ))}
      </ul>
      <div
        // Si se desliza, también con el teclado (WCAG 2.1.1).
        role="group"
        aria-label={`${label}. Se desliza a lo ancho.`}
        tabIndex={0}
        className="overflow-x-auto rounded-control focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-foco"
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
          {shown.map((line, lineIndex) => {
            const stroke = STROKES[lineIndex] ?? STROKES[0];
            const path = points
              .map(
                (_, index) => `${index === 0 ? 'M' : 'L'}${x(index)} ${y(line.values[index] ?? 0)}`,
              )
              .join('');
            return (
              <g key={line.id}>
                {points.length > 1 ? (
                  <path
                    d={path}
                    fill="none"
                    strokeWidth="2.5"
                    strokeLinejoin="round"
                    strokeLinecap="round"
                    strokeDasharray={stroke.dash}
                    className={stroke.line}
                  />
                ) : null}
                {points.map((point, index) => (
                  <g key={`${point.label}-${index}`}>
                    <circle
                      cx={x(index)}
                      cy={y(line.values[index] ?? 0)}
                      r="4"
                      className={stroke.dot}
                    />
                    {shown.length === 1 ? (
                      <text
                        x={x(index)}
                        y={y(line.values[index] ?? 0) - 10}
                        textAnchor="middle"
                        className="fill-texto text-xs font-semibold tabular-nums"
                      >
                        {format(line.values[index] ?? 0)}
                      </text>
                    ) : null}
                  </g>
                ))}
              </g>
            );
          })}
          {points.map((point, index) =>
            index % every === 0 ? (
              <text
                key={`${point.label}-${index}`}
                x={x(index)}
                y={HEIGHT - 14}
                textAnchor="middle"
                className="fill-secundario text-xs"
              >
                {point.label}
              </text>
            ) : null,
          )}
        </svg>
      </div>
    </div>
  );
}

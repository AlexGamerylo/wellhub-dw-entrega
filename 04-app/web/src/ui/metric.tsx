import type { ReactNode } from 'react';
import { cn } from './cn.ts';
import { MiniBars, type MiniBarsValue } from './mini-bars.tsx';

const numero = new Intl.NumberFormat('es-EC');
const porcentaje = new Intl.NumberFormat('es-EC', { maximumFractionDigits: 1 });

/**
 * La comparación con el periodo anterior, dicha con palabras (nunca solo el color):
 * «Subió 1 200 (+8 %) frente a 15 000», «Bajó…», «Igual…». `mejorSi` dice si subir es bueno
 * (check-ins) o malo (tasa de rechazo), para elegir el tono.
 */
export function compareWords(
  value: number,
  previous: number,
  format: (value: number) => string = numero.format,
  mejorSi: 'sube' | 'baja' = 'sube',
  formatCambio?: (change: number) => string,
): { word: string; rest: string; tone: 'bueno' | 'malo' | 'igual' } {
  const change = value - previous;
  const rest = ` frente a ${format(previous)}`;
  const cambio = (formatCambio ?? format)(Math.abs(change));
  // Si el cambio redondeado se lee como cero («0,0 pts»), se dice «Igual» y no «Subió 0,0».
  if (Math.abs(change) < 1e-9 || !/[1-9]/.test(cambio)) return { word: 'Igual', rest, tone: 'igual' };
  // El cambio relativo solo si se nota (≥ 0,05 %) y si la cifra no es ya un porcentaje.
  const rel = previous !== 0 ? Math.abs(change / previous) * 100 : 0;
  const relativo =
    !formatCambio && rel >= 0.05 ? ` (${change > 0 ? '+' : '−'}${porcentaje.format(rel)} %)` : '';
  const sube = change > 0;
  return {
    word: `${sube ? 'Subió' : 'Bajó'} ${cambio}${relativo}`,
    rest,
    tone: sube === (mejorSi === 'sube') ? 'bueno' : 'malo',
  };
}

/**
 * Una cifra clave (KPI): la etiqueta con su ícono, la cifra grande, las mini barras si hay serie
 * y la comparación con palabras. Es un grupo de `dt` y `dd`: va dentro de un `<dl>`.
 */
export function Metric({
  label,
  value,
  previous,
  icon,
  format = numero.format,
  mejorSi = 'sube',
  formatCambio,
  note,
  series,
  seriesLabel,
  className,
}: {
  label: string;
  value: number;
  /** Sin periodo anterior (`null`), no hay comparación. */
  previous: number | null;
  icon?: ReactNode;
  format?: (value: number) => string;
  mejorSi?: 'sube' | 'baja';
  /** Cómo se escribe el cambio, si no es como la cifra (una tasa cambia en puntos). */
  formatCambio?: (change: number) => string;
  /** Una aclaración corta bajo la comparación («Sin filtro de sede»). */
  note?: ReactNode;
  series?: readonly MiniBarsValue[];
  seriesLabel?: string;
  className?: string;
}) {
  const compare = previous === null ? null : compareWords(value, previous, format, mejorSi, formatCambio);
  return (
    <div
      className={cn(
        'grid content-start gap-1 rounded-panel border border-borde bg-superficie px-4 py-3.5',
        className,
      )}
    >
      <dt className="flex min-h-6 items-start gap-2 text-sm leading-snug text-secundario">
        {icon ? (
          <span aria-hidden="true" className="mt-px flex-none [&>svg]:size-5">
            {icon}
          </span>
        ) : null}
        <span>{label}</span>
      </dt>
      <dd className="text-2xl font-bold tracking-tight tabular-nums sm:text-3xl">{format(value)}</dd>
      {series ? (
        <dd>
          <MiniBars values={series} label={seriesLabel ?? `${label}, mes por mes`} />
        </dd>
      ) : null}
      <dd className="text-sm text-secundario">
        {compare ? (
          <>
            <b
              className={cn(
                'font-bold',
                compare.tone === 'bueno' && 'text-exito',
                compare.tone === 'malo' && 'text-aviso',
              )}
            >
              {compare.word}
            </b>
            {compare.rest}
          </>
        ) : (
          'Sin año anterior para comparar'
        )}
      </dd>
      {note ? <dd className="text-xs text-secundario">{note}</dd> : null}
    </div>
  );
}

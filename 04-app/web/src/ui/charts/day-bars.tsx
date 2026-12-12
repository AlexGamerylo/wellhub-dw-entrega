import { cn } from '../cn.ts';

/** Un día de la gráfica: su valor, cómo se dice completo y, si lleva marca en el eje, su texto. */
export interface DayBarsItem {
  /** Clave estable (la fecha). */
  id: string;
  value: number;
  /** El día dicho completo («el 3 de octubre»), para el lector de pantalla. */
  label: string;
  /** La marca bajo la barra («lun», «3 oct»); los días sin marca van sin texto. */
  tick?: string;
}

/**
 * Barras verticales, una por día (EC-5b §2; ficha en `manual/componentes/graficas.md`): un solo
 * color de datos, los días sin nadie como una pista fina y las marcas del eje solo donde las pide
 * la pantalla (cada día en una semana, una por semana en 90 días). Como en las demás gráficas, el
 * dibujo es decorativo: lo dice con texto el `ChartFrame` y la tabla trae los mismos números.
 *
 * - `label`: lo que cuentan las barras, para el lector de pantalla («Personas nuevas por día»).
 * - `unit`: cómo se escribe un valor («3 personas»); por defecto, el número.
 */
export function DayBars({
  items,
  label,
  unit = (value) => String(value),
  className,
}: {
  items: readonly DayBarsItem[];
  label: string;
  unit?: (value: number) => string;
  className?: string;
}) {
  const highest = Math.max(1, ...items.map((item) => item.value));
  const total = items.reduce((sum, item) => sum + item.value, 0);
  const top = items.reduce<DayBarsItem | null>(
    (best, item) => (item.value > (best?.value ?? 0) ? item : best),
    null,
  );
  const spoken = top
    ? `${unit(total)} en ${items.length} días; el día con más fue ${top.label}, con ${unit(top.value)}.`
    : 'Nadie nuevo en estos días.';
  return (
    <div className={cn('grid gap-1', className)}>
      <p aria-hidden="true" className="text-xs text-secundario tabular-nums">
        Hasta {highest} por día
      </p>
      <div role="img" aria-label={`${label}. ${spoken} Los números de cada día están en la tabla.`}>
        <div aria-hidden="true" className="flex h-36 items-end gap-px">
          {items.map((item) => (
            <span
              key={item.id}
              data-empty={item.value === 0 || undefined}
              className="flex h-full min-w-0 flex-1 items-end bg-hundido"
            >
              {item.value > 0 ? (
                <span
                  className="block w-full rounded-t-campo bg-grafico-1"
                  style={{ height: `${Math.max((item.value / highest) * 100, 3)}%` }}
                />
              ) : null}
            </span>
          ))}
        </div>
        <div aria-hidden="true" className="flex gap-px">
          {items.map((item) => (
            <span key={item.id} className="relative block h-6 min-w-0 flex-1">
              {item.tick ? (
                <span className="absolute top-1 left-1/2 -translate-x-1/2 text-xs whitespace-nowrap text-secundario">
                  {item.tick}
                </span>
              ) : null}
            </span>
          ))}
        </div>
      </div>
    </div>
  );
}

import { cn } from './cn.ts';

/** El valor de un día: un número, o `null` si ese día no hay dato. */
export type MiniBarsValue = number | null;

/** Cómo se dice un día en el `aria-label`: «hoy», «ayer» o el nombre que dé la pantalla. */
function dayName(index: number, total: number, names?: readonly string[]): string {
  const given = names?.[index];
  if (given) return index === total - 1 ? `${given} (hoy)` : given;
  const ago = total - 1 - index;
  if (ago === 0) return 'hoy';
  return ago === 1 ? 'ayer' : `hace ${ago} días`;
}

/**
 * Siete barras pequeñas, una por día, bajo una cifra (EC-5b; reglas en `manual/componentes/graficas.md`).
 * 36 px de alto, un solo color de datos (`accion`), el día sin datos o en cero como una raya, el
 * primer día y «hoy» al pie. La gráfica es una imagen con `aria-label` que dice los siete valores.
 *
 * - `values`: del día más antiguo al de hoy; a la barra más alta le toca todo el alto.
 * - `label`: lo que cuentan las barras («Sellos sumados por día»); abre el `aria-label`.
 * - `days`: nombre de cada día para el lector de pantalla («lunes»); sin él, «hace 3 días».
 * - `firstLabel`: lo que va al pie a la izquierda («ma»); «hoy» va siempre a la derecha.
 * - `unit`: cómo se dice el valor de un día (por defecto, el número solo).
 */
export function MiniBars({
  values,
  label,
  days,
  firstLabel,
  unit = (value) => String(value),
  className,
}: {
  values: readonly MiniBarsValue[];
  label: string;
  days?: readonly string[];
  firstLabel?: string;
  unit?: (value: number) => string;
  className?: string;
}) {
  const highest = Math.max(1, ...values.map((value) => value ?? 0));
  const spoken = values
    .map(
      (value, index) =>
        `${dayName(index, values.length, days)}: ${value === null ? 'sin datos' : unit(value)}`,
    )
    .join(', ');
  return (
    <div className={cn('grid gap-0.5', className)}>
      <div role="img" aria-label={`${label}. ${spoken}`} className="flex h-9 items-end gap-1">
        {values.map((value, index) => (
          <span key={index} className="flex h-full min-w-0 flex-1 items-end justify-center">
            <span
              aria-hidden="true"
              data-empty={!value || undefined}
              className={cn(
                'block w-full max-w-6',
                value ? 'rounded-t-campo bg-grafico-1' : 'rounded-full bg-borde-fuerte',
              )}
              style={{ height: value ? `${Math.max((value / highest) * 100, 8)}%` : '2px' }}
            />
          </span>
        ))}
      </div>
      <p aria-hidden="true" className="flex justify-between text-xs text-secundario">
        <span>{firstLabel ?? ''}</span>
        <span>hoy</span>
      </p>
    </div>
  );
}

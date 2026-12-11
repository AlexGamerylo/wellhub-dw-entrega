import type { ReactNode } from 'react';
import { Button } from '../button.tsx';
import { cn } from '../cn.ts';
import { Skeleton } from '../data.tsx';

/**
 * El marco de una gráfica para quien no es experto (EC-5b §2; kit: graficos.html, «Marco»): una
 * frase en negrita que la resume, encima del dibujo, y la tabla con los mismos números a un toque.
 * La tabla es el equivalente accesible, no un extra. El título como pregunta lo pone la `Section`
 * de la pantalla, o `title` si el marco va suelto.
 *
 * - `summary`: el hallazgo («Llegaron 18 personas nuevas, 4 más que el mes pasado»).
 * - `table`: la tabla (`Table` de @crm/ui, con su `caption`).
 * - `state`: `cargando`, `vacio` y `error` ocupan el mismo alto que el dibujo, para que nada salte.
 */
export function ChartFrame({
  summary,
  table,
  children,
  title,
  source,
  state = 'listo',
  emptyTitle = 'Aún no hay datos en este período',
  emptyText,
  emptyAction,
  errorTitle = 'No pudimos cargar el gráfico',
  onRetry,
  loadingText = 'Cargando el gráfico…',
  className,
}: {
  summary: ReactNode;
  table?: ReactNode;
  children: ReactNode;
  /** «Ventas por día», si no lo pone la `Section`. */
  title?: string;
  /** «Fuente: ventas del local · actualizado hoy a las 10:42». */
  source?: ReactNode;
  state?: 'listo' | 'cargando' | 'vacio' | 'error';
  emptyTitle?: string;
  emptyText?: ReactNode;
  emptyAction?: ReactNode;
  errorTitle?: string;
  onRetry?: () => void;
  loadingText?: string;
  className?: string;
}) {
  const ready = state === 'listo';
  return (
    <div className={cn('grid min-w-0 gap-4', className)}>
      {title ? <h3 className="text-base font-semibold">{title}</h3> : null}
      {state === 'error' ? (
        <p className="font-semibold text-secundario">No se pudo calcular el hallazgo.</p>
      ) : state === 'listo' ? (
        <p className="font-semibold">{summary}</p>
      ) : null}
      {ready ? (
        children
      ) : (
        <div
          role={state === 'error' ? 'alert' : state === 'cargando' ? 'status' : undefined}
          className="grid aspect-[2/1] max-h-90 place-content-center justify-items-center gap-2 rounded-panel border border-borde px-4 text-center"
        >
          {state === 'cargando' ? (
            <>
              <span className="sr-only">{loadingText}</span>
              <Skeleton className="h-24 w-48" />
              <Skeleton className="w-40" />
            </>
          ) : state === 'vacio' ? (
            <>
              <p className="text-sm font-semibold">{emptyTitle}</p>
              {emptyText ? (
                <p className="max-w-[44ch] text-sm text-secundario">{emptyText}</p>
              ) : null}
              {emptyAction ? <div className="mt-1">{emptyAction}</div> : null}
            </>
          ) : (
            <>
              <p className="text-sm font-semibold">{errorTitle}</p>
              <p className="max-w-[44ch] text-sm text-secundario">
                Revisa tu conexión e inténtalo de nuevo.
              </p>
              {onRetry ? (
                <Button variant="secundario" size="s" onClick={onRetry} className="mt-1">
                  Reintentar
                </Button>
              ) : null}
            </>
          )}
        </div>
      )}
      {ready && table ? (
        <details className="group">
          <summary className="inline-flex min-h-11 cursor-pointer list-none items-center gap-1.5 font-semibold text-accion [&::-webkit-details-marker]:hidden">
            <svg
              aria-hidden="true"
              viewBox="0 0 24 24"
              className="size-4 fill-none stroke-current stroke-2 transition-transform duration-(--dur-corta) ease-movimiento group-open:rotate-90"
            >
              <path d="m9 18 6-6-6-6" />
            </svg>
            Ver los números en una tabla
          </summary>
          <div className="pt-2">{table}</div>
        </details>
      ) : null}
      {source ? <p className="text-xs text-secundario">{source}</p> : null}
    </div>
  );
}

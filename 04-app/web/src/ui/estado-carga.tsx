import type { ReactNode } from 'react';
import type { Estado } from '../api.ts';
import { Button } from './button.tsx';
import { Skeleton } from './data.tsx';

/**
 * Lo común de cada pantalla mientras llega la respuesta: esqueleto al cargar, un solo aviso con
 * «Reintentar» si falla y, si llegó, el contenido.
 */
export function EstadoCarga<T>({
  estado,
  reintentar,
  children,
  alto = 'h-96',
}: {
  estado: Estado<T>;
  reintentar: () => void;
  children: (datos: T) => ReactNode;
  alto?: string;
}) {
  if (estado.tipo === 'cargando') {
    return (
      <div role="status" className="grid gap-4">
        <span className="sr-only">Cargando…</span>
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-3">
          <Skeleton className="h-28 rounded-panel" />
          <Skeleton className="h-28 rounded-panel" />
          <Skeleton className="h-28 rounded-panel" />
        </div>
        <Skeleton className={`${alto} rounded-panel`} />
      </div>
    );
  }
  if (estado.tipo === 'error') {
    return (
      <div role="alert" className="grid justify-items-start gap-2 rounded-panel border border-borde bg-superficie p-5">
        <p className="font-semibold">No pudimos leer el Data Warehouse</p>
        <p className="text-sm text-secundario">{estado.mensaje}</p>
        <Button variant="secundario" size="s" onClick={reintentar}>
          Reintentar
        </Button>
      </div>
    );
  }
  return <>{children(estado.datos)}</>;
}

/** Nota corta bajo un bloque (filtros que no aplican, de dónde salen los datos). */
export function Nota({ children }: { children: ReactNode }) {
  if (!children) return null;
  return <p className="text-xs text-secundario">{children}</p>;
}

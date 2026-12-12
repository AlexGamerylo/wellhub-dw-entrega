import type { ReactNode } from 'react';
import { cn } from './cn.ts';

export type Columna<T> = {
  titulo: string;
  valor: (fila: T) => ReactNode;
  /** Las cifras van a la derecha, con ancho fijo. */
  numerica?: boolean;
};

/** Tabla de datos simple: cabecera hundida, filas con divisor y cifras alineadas a la derecha. */
export function Tabla<T>({
  caption,
  columnas,
  filas,
  clave,
  className,
}: {
  caption: string;
  columnas: Columna<T>[];
  filas: readonly T[];
  clave: (fila: T) => string;
  className?: string;
}) {
  return (
    <div className={cn('overflow-x-auto rounded-control border border-borde', className)}>
      <table data-densidad="compacta" className="w-full border-collapse text-sm">
        <caption className="sr-only">{caption}</caption>
        <thead className="bg-hundido text-left text-xs text-secundario">
          <tr>
            {columnas.map((c) => (
              <th
                key={c.titulo}
                scope="col"
                className={cn('h-(--alto-fila) px-3 font-semibold', c.numerica && 'text-right')}
              >
                {c.titulo}
              </th>
            ))}
          </tr>
        </thead>
        <tbody className="bg-superficie">
          {filas.map((fila) => (
            <tr key={clave(fila)} className="border-t border-borde hover:bg-superficie-encima">
              {columnas.map((c, i) =>
                i === 0 ? (
                  <th key={c.titulo} scope="row" className="h-(--alto-fila) px-3 text-left font-medium">
                    {c.valor(fila)}
                  </th>
                ) : (
                  <td
                    key={c.titulo}
                    className={cn('h-(--alto-fila) px-3', c.numerica && 'text-right tabular-nums')}
                  >
                    {c.valor(fila)}
                  </td>
                ),
              )}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}

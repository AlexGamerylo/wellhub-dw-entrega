import type React from 'react';
/** Cifra simple, sin comparación: va dentro de un `<dl>`. */
export function Cifra({ etiqueta, valor, nota }: { etiqueta: string; valor: string; nota?: string }) {
  return (
    <div className="grid content-start gap-1 rounded-panel border border-borde bg-superficie px-4 py-3.5">
      <dt className="text-sm text-secundario">{etiqueta}</dt>
      <dd className="text-2xl font-bold tracking-tight tabular-nums sm:text-3xl">{valor}</dd>
      {nota ? <dd className="text-xs text-secundario">{nota}</dd> : null}
    </div>
  );
}

/** Fila de cifras: 2 columnas en el teléfono y hasta 4 en escritorio. */
export function FilaCifras({ children }: { children: React.ReactNode }) {
  return <dl className="grid grid-cols-2 gap-3 lg:grid-cols-4">{children}</dl>;
}

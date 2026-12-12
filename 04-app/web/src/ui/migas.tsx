/** Un paso del camino del drill-down; el último es donde estás. */
export type Miga = { texto: string; ir?: () => void };

/** Migas de pan del drill-down: cada paso anterior sube a ese nivel (roll-up). */
export function Migas({ pasos, etiqueta }: { pasos: Miga[]; etiqueta: string }) {
  return (
    <nav aria-label={etiqueta}>
      <ol className="flex flex-wrap items-center gap-x-2 gap-y-1 text-sm">
        {pasos.map((paso, i) => {
          const ultimo = i === pasos.length - 1;
          return (
            <li key={paso.texto} className="flex items-center gap-2">
              {ultimo || !paso.ir ? (
                <span aria-current={ultimo ? 'location' : undefined} className="font-semibold">
                  {paso.texto}
                </span>
              ) : (
                <button
                  type="button"
                  onClick={paso.ir}
                  className="min-h-8 cursor-pointer text-accion underline decoration-enlace-subrayado underline-offset-[0.15em] hover:decoration-current"
                >
                  {paso.texto}
                </button>
              )}
              {ultimo ? null : (
                <span aria-hidden="true" className="text-secundario">
                  /
                </span>
              )}
            </li>
          );
        })}
      </ol>
    </nav>
  );
}

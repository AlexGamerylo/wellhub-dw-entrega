import { useCallback, useEffect, useState } from 'react';

export type Estado<T> =
  | { tipo: 'cargando' }
  | { tipo: 'error'; mensaje: string }
  | { tipo: 'listo'; datos: T };

/** Pide `ruta` a la API cada vez que cambia y devuelve su estado; `reintentar` la vuelve a pedir. */
export function useConsulta<T>(ruta: string): Estado<T> & { reintentar: () => void } {
  const [estado, setEstado] = useState<Estado<T>>({ tipo: 'cargando' });
  const [intento, setIntento] = useState(0);
  const reintentar = useCallback(() => setIntento((n) => n + 1), []);

  useEffect(() => {
    const control = new AbortController();
    setEstado({ tipo: 'cargando' });
    fetch(ruta, { signal: control.signal })
      .then(async (respuesta) => {
        const cuerpo = await respuesta.json();
        if (!respuesta.ok) throw new Error(cuerpo.error ?? `Error ${respuesta.status}`);
        setEstado({ tipo: 'listo', datos: cuerpo as T });
      })
      .catch((error: unknown) => {
        if (control.signal.aborted) return;
        setEstado({ tipo: 'error', mensaje: error instanceof Error ? error.message : 'Error' });
      });
    return () => control.abort();
  }, [ruta, intento]);

  return { ...estado, reintentar };
}

import { useRouteError } from 'react-router';
import { Button } from '../ui/button.tsx';

/** Si una pantalla falla, se dice qué pasó y se ofrece recargar, en vez de una página en blanco. */
export function ErrorDePantalla() {
  const error = useRouteError();
  const detalle = error instanceof Error ? error.message : String(error);
  return (
    <main className="mx-auto grid max-w-(--ancho-lectura) justify-items-start gap-3 px-4 py-16">
      <h1 className="text-2xl font-bold">Algo falló al mostrar esta pantalla</h1>
      <p className="text-secundario">Recarga la página. Si vuelve a pasar, este es el detalle técnico:</p>
      <pre className="w-full overflow-x-auto rounded-control bg-hundido p-3 font-mono text-xs">{detalle}</pre>
      <Button onClick={() => window.location.reload()}>Recargar</Button>
    </main>
  );
}

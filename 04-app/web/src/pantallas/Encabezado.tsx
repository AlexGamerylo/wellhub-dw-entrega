import { useLocation } from 'react-router';
import { PANTALLAS } from '../pantallas.tsx';

/** Título de la pantalla y la pregunta de negocio que responde. */
export function Encabezado() {
  const { pathname } = useLocation();
  const pantalla = PANTALLAS.find((p) => pathname === `/${p.ruta}`);
  if (!pantalla) return null;
  return (
    <div className="grid gap-1">
      <h1 className="text-2xl font-bold">{pantalla.nombre}</h1>
      <p className="text-secundario">{pantalla.pregunta}</p>
    </div>
  );
}

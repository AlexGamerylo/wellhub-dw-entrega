import { NavLink, Outlet, useLocation } from 'react-router';
import { cn } from '../ui/cn.ts';
import { PANTALLAS } from '../pantallas.tsx';
import { BarraFiltros } from './BarraFiltros.tsx';

/** Marco común: banda grafito con el nombre, pestañas de las pantallas y filtros comunes. */
export function Marco() {
  const { search } = useLocation();
  return (
    <div className="min-h-dvh">
      <header className="tono-oscuro bg-estructura">
        <div className="mx-auto flex max-w-(--ancho-contenido) flex-wrap items-baseline justify-between gap-x-6 gap-y-1 px-4 pt-5 pb-0 sm:px-6">
          <p className="text-lg font-bold">
            Wellhub <span className="font-normal text-secundario">· Panel de gerencia</span>
          </p>
          <p className="text-sm text-secundario">Datos de enero de 2024 al 30 de noviembre de 2026</p>
        </div>
        <nav aria-label="Pantallas" className="mx-auto max-w-(--ancho-contenido) px-2 sm:px-4">
          <ul className="flex gap-1 overflow-x-auto pt-3">
            {PANTALLAS.map((p) => (
              <li key={p.ruta} className="flex-none">
                <NavLink
                  to={{ pathname: `/${p.ruta}`, search }}
                  className={({ isActive }) =>
                    cn(
                      'inline-flex min-h-11 items-center rounded-t-control px-3 text-ui font-medium text-secundario no-underline transition-colors duration-(--dur-rapida) hover:text-texto',
                      isActive && 'text-texto shadow-marca-seleccion-abajo',
                    )
                  }
                >
                  {p.nombre}
                </NavLink>
              </li>
            ))}
          </ul>
        </nav>
      </header>
      <BarraFiltros />
      <main className="mx-auto grid max-w-(--ancho-contenido) gap-10 px-4 pt-8 pb-16 sm:px-6">
        <Outlet />
      </main>
    </div>
  );
}

import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import { createBrowserRouter, Navigate, RouterProvider } from 'react-router';
import './estilos.css';
import { ErrorDePantalla } from './marco/ErrorDePantalla.tsx';
import { Marco } from './marco/Marco.tsx';
import { PANTALLAS } from './pantallas.tsx';

const router = createBrowserRouter([
  {
    path: '/',
    element: <Marco />,
    errorElement: <ErrorDePantalla />,
    children: [
      { index: true, element: <Navigate to="/resumen" replace /> },
      ...PANTALLAS.map((p) => ({ path: p.ruta, element: p.elemento })),
    ],
  },
]);

createRoot(document.getElementById('raiz')!).render(
  <StrictMode>
    <RouterProvider router={router} />
  </StrictMode>,
);

import type { ReactNode } from 'react';
import { Pendiente } from './pantallas/Pendiente.tsx';
import { Resumen } from './pantallas/Resumen.tsx';

export type Pantalla = {
  ruta: string;
  nombre: string;
  /** La pregunta de negocio que responde la pantalla. */
  pregunta: string;
  elemento: ReactNode;
};

const pendiente = (semana: number, piezas: string) => <Pendiente semana={semana} piezas={piezas} />;

export const PANTALLAS: Pantalla[] = [
  {
    ruta: 'resumen',
    nombre: 'Resumen',
    pregunta: '¿Cómo va el negocio en el período?',
    elemento: <Resumen />,
  },
  {
    ruta: 'tendencias',
    nombre: 'Tendencias',
    pregunta: '¿Cuándo se usa el beneficio?',
    elemento: pendiente(2, 'Check-ins e ingresos con drill-down año → trimestre → mes y el mapa de calor día × hora.'),
  },
  {
    ruta: 'empresas',
    nombre: 'Empresas',
    pregunta: '¿Qué empresas aprovechan el beneficio?',
    elemento: pendiente(2, 'Top 10 empresas, visitas por usuario activo y uso por modalidad y rango de subsidio.'),
  },
  {
    ruta: 'partners',
    nombre: 'Partners y sedes',
    pregunta: '¿Dónde se usa y cuánto pagamos?',
    elemento: pendiente(3, 'Check-ins y pago por tipo de partner, ciudad y sede, con la tarifa promedio.'),
  },
  {
    ruta: 'planes',
    nombre: 'Planes',
    pregunta: '¿Qué plan rinde más?',
    elemento: pendiente(3, 'Usuarios e ingresos por plan y costo por visita contra lo que se cobra.'),
  },
  {
    ruta: 'clases',
    nombre: 'Clases y reservas',
    pregunta: '¿Qué clases se llenan y cuáles se cancelan?',
    elemento: pendiente(3, 'Reservas por categoría, cancelación, asistencia, ocupación y anticipación.'),
  },
  {
    ruta: 'validacion',
    nombre: 'Validación',
    pregunta: '¿Cuántos check-ins se rechazan y por qué?',
    elemento: pendiente(3, 'Estados por método de validación, distancia a la sede y minutos hasta la confirmación.'),
  },
];

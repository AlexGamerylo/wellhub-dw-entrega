import type { ReactNode } from 'react';
import { Clases } from './pantallas/Clases.tsx';
import { Empresas } from './pantallas/Empresas.tsx';
import { Partners } from './pantallas/Partners.tsx';
import { Planes } from './pantallas/Planes.tsx';
import { Resumen } from './pantallas/Resumen.tsx';
import { Tendencias } from './pantallas/Tendencias.tsx';
import { Validacion } from './pantallas/Validacion.tsx';

export type Pantalla = {
  ruta: string;
  nombre: string;
  /** La pregunta de negocio que responde la pantalla. */
  pregunta: string;
  elemento: ReactNode;
};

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
    elemento: <Tendencias />,
  },
  {
    ruta: 'empresas',
    nombre: 'Empresas',
    pregunta: '¿Qué empresas aprovechan el beneficio?',
    elemento: <Empresas />,
  },
  {
    ruta: 'partners',
    nombre: 'Partners y sedes',
    pregunta: '¿Dónde se usa y cuánto pagamos?',
    elemento: <Partners />,
  },
  {
    ruta: 'planes',
    nombre: 'Planes',
    pregunta: '¿Qué plan rinde más?',
    elemento: <Planes />,
  },
  {
    ruta: 'clases',
    nombre: 'Clases y reservas',
    pregunta: '¿Qué clases se llenan y cuáles se cancelan?',
    elemento: <Clases />,
  },
  {
    ruta: 'validacion',
    nombre: 'Validación',
    pregunta: '¿Cuántos check-ins se rechazan y por qué?',
    elemento: <Validacion />,
  },
];

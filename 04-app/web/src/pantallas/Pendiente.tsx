import { Empty } from '../ui/data.tsx';
import { Icon } from '../ui/icon.tsx';
import { graficoBarras } from '../ui/iconos/general.ts';
import { Encabezado } from './Encabezado.tsx';

/** Pantalla que todavía no se construye: dice qué va a mostrar y cuándo. */
export function Pendiente({ semana, piezas }: { semana: number; piezas: string }) {
  return (
    <>
      <Encabezado />
      <Empty icon={<Icon icon={graficoBarras} />} title={`Se construye en la semana ${semana}`}>
        {piezas}
      </Empty>
    </>
  );
}

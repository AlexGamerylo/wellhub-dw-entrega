import { useConsulta } from '../api.ts';
import { avisoSinFiltro, useFiltros } from '../filtros.ts';
import { fmtNumero, fmtUsd, fmtUsdCentavos } from '../formato.ts';
import { BarList } from '../ui/charts/bar-list.tsx';
import { ChartFrame } from '../ui/charts/chart-frame.tsx';
import { DonutChart } from '../ui/charts/donut-chart.tsx';
import { Section } from '../ui/data.tsx';
import { EstadoCarga } from '../ui/estado-carga.tsx';
import { Tabla } from '../ui/tabla.tsx';
import { Encabezado } from './Encabezado.tsx';

type Plan = {
  codigo: string;
  nombre: string;
  nivel: number;
  precio_base: number;
  usuarios_con_cobro: number;
  ingresos: number;
  aprobados: number;
  usuarios_activos: number;
  pagos: number;
  visitas_por_usuario: number;
  costo_por_visita: number;
  ingreso_por_visita: number;
};
type RespuestaPlanes = { planes: Plan[]; sinFiltroEnIngresos: string[] };

const decimal = (v: number) => v.toLocaleString('es-EC', { minimumFractionDigits: 1, maximumFractionDigits: 1 });

export function Planes() {
  const { consulta } = useFiltros();
  const estado = useConsulta<RespuestaPlanes>(`/api/planes?${consulta}`);
  return (
    <>
      <Encabezado />
      <EstadoCarga estado={estado} reintentar={estado.reintentar}>
        {(datos) => <Contenido datos={datos} />}
      </EstadoCarga>
    </>
  );
}

function Contenido({ datos }: { datos: RespuestaPlanes }) {
  const planes = datos.planes;
  if (planes.length === 0) {
    return (
      <p className="rounded-panel border border-borde bg-superficie p-5 text-secundario">
        No hay cobros ni visitas con estos filtros. Prueba quitando alguno.
      </p>
    );
  }
  const masIngresos = [...planes].sort((a, b) => b.ingresos - a.ingresos)[0]!;
  const masUso = [...planes].sort((a, b) => b.visitas_por_usuario - a.visitas_por_usuario)[0]!;
  const margenes = planes.map((p) => ({ ...p, margen: p.ingreso_por_visita - p.costo_por_visita }));
  const menorMargen = [...margenes].sort((a, b) => a.margen - b.margen)[0]!;
  const nota = avisoSinFiltro(datos.sinFiltroEnIngresos, 'un cobro no es de una sede.');

  return (
    <>
      <div className="grid gap-10 lg:grid-cols-2 lg:gap-8">
        <Section title="¿Cuántos usuarios tiene cada plan?" description="Usuarios con al menos un cobro aprobado en el período.">
          <ChartFrame
            summary={`${masIngresos.nombre} es el plan que más ingresa: ${fmtUsd(masIngresos.ingresos)}.`}
            source={nota}
            table={
              <Tabla
                caption="Usuarios e ingresos por plan"
                filas={planes}
                clave={(p) => p.codigo}
                columnas={[
                  { titulo: 'Plan', valor: (p) => p.nombre },
                  { titulo: 'Precio base', valor: (p) => fmtUsdCentavos(p.precio_base), numerica: true },
                  { titulo: 'Usuarios', valor: (p) => fmtNumero(p.usuarios_con_cobro), numerica: true },
                  { titulo: 'Ingresos', valor: (p) => fmtUsd(p.ingresos), numerica: true },
                ]}
              />
            }
          >
            <DonutChart
              label="Usuarios con cobro por plan"
              format={fmtNumero}
              totalLabel="usuarios"
              items={planes.map((p) => ({ label: p.nombre, value: p.usuarios_con_cobro }))}
            />
          </ChartFrame>
        </Section>
        <Section title="¿Quién usa más el beneficio?" description="Check-ins aprobados por usuario activo, según el plan.">
          <ChartFrame summary={`Los usuarios de ${masUso.nombre} van más: ${decimal(masUso.visitas_por_usuario)} visitas cada uno.`}>
            <BarList
              label="Visitas por usuario activo según el plan"
              format={decimal}
              items={planes.map((p) => ({
                id: p.codigo,
                label: p.nombre,
                value: p.visitas_por_usuario,
                note: `${fmtNumero(p.usuarios_activos)} usuarios`,
              }))}
            />
          </ChartFrame>
        </Section>
      </div>
      <Section
        title="¿Cuánto cuesta cada visita frente a lo que se cobra?"
        description="Por visita aprobada: lo que se paga al partner y lo que se cobró en el plan."
      >
        <ChartFrame
          summary={`El margen por visita más bajo es el de ${menorMargen.nombre}: se cobran ${fmtUsdCentavos(menorMargen.ingreso_por_visita)} y se pagan ${fmtUsdCentavos(menorMargen.costo_por_visita)}.`}
          source={nota}
        >
          <Tabla
            caption="Costo y cobro por visita según el plan"
            filas={margenes}
            clave={(p) => p.codigo}
            columnas={[
              { titulo: 'Plan', valor: (p) => p.nombre },
              { titulo: 'Visitas', valor: (p) => fmtNumero(p.aprobados), numerica: true },
              { titulo: 'Pago al partner por visita', valor: (p) => fmtUsdCentavos(p.costo_por_visita), numerica: true },
              { titulo: 'Cobro por visita', valor: (p) => fmtUsdCentavos(p.ingreso_por_visita), numerica: true },
              { titulo: 'Margen por visita', valor: (p) => fmtUsdCentavos(p.margen), numerica: true },
            ]}
          />
        </ChartFrame>
      </Section>
    </>
  );
}

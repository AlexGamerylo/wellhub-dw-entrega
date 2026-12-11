import { useSearchParams } from 'react-router';
import { useConsulta } from '../api.ts';
import { useFiltros } from '../filtros.ts';
import { fmtNumero, fmtUsd, fmtUsdCentavos } from '../formato.ts';
import { BarList } from '../ui/charts/bar-list.tsx';
import { ChartFrame } from '../ui/charts/chart-frame.tsx';
import { DonutChart } from '../ui/charts/donut-chart.tsx';
import { Cifra, FilaCifras } from '../ui/cifra.tsx';
import { Section } from '../ui/data.tsx';
import { EstadoCarga } from '../ui/estado-carga.tsx';
import { Migas } from '../ui/migas.tsx';
import { Tabla } from '../ui/tabla.tsx';
import { Encabezado } from './Encabezado.tsx';

type Fila = {
  id: string;
  nombre: string;
  aprobados: number;
  pagos: number;
  tarifa_promedio: number | null;
  sedes: number;
  partners: number;
  nombre_partner?: string;
  tipo_partner?: string;
};
type RespuestaPartners = {
  nivel: 'pais' | 'ciudad' | 'sede';
  ciudad: string | null;
  total: Fila | null;
  lugares: Fila[];
  tipos: Fila[];
  sedes: Fila[];
};

const TIPO: Record<string, string> = {
  GIMNASIO: 'Gimnasio',
  ESTUDIO: 'Estudio',
  APP: 'App',
  ENTRENADOR: 'Entrenador',
  OTRO: 'Otro',
};
const NIVEL = { pais: 'país', ciudad: 'ciudad', sede: 'sede' } as const;

export function Partners() {
  const { consulta, cambiar, valores } = useFiltros();
  const [params, setParams] = useSearchParams();
  const ciudad = params.get('ciudad');
  const ruta = `/api/partners?${consulta}${ciudad && valores.pais ? `&ciudad=${encodeURIComponent(ciudad)}` : ''}`;
  const estado = useConsulta<RespuestaPartners>(ruta);

  function ponerCiudad(nueva: string | null) {
    const siguiente = new URLSearchParams(params);
    if (nueva) siguiente.set('ciudad', nueva);
    else siguiente.delete('ciudad');
    setParams(siguiente);
  }
  /** Bajar de nivel: el país es el filtro común (slice); la ciudad, propia de esta pantalla. */
  function bajar(nivel: RespuestaPartners['nivel'], id: string) {
    if (nivel === 'pais') cambiar('pais', id);
    else if (nivel === 'ciudad') ponerCiudad(id);
  }
  function subirATodos() {
    const siguiente = new URLSearchParams(params);
    siguiente.delete('pais');
    siguiente.delete('ciudad');
    setParams(siguiente);
  }

  return (
    <>
      <Encabezado />
      <EstadoCarga estado={estado} reintentar={estado.reintentar}>
        {(datos) => (
          <>
            <Migas
              etiqueta="Nivel geográfico"
              pasos={[
                { texto: 'Todos los países', ir: subirATodos },
                ...(valores.pais ? [{ texto: nombrePais(valores.pais), ir: () => ponerCiudad(null) }] : []),
                ...(datos.ciudad ? [{ texto: datos.ciudad }] : []),
              ]}
            />
            <Contenido datos={datos} bajar={bajar} />
          </>
        )}
      </EstadoCarga>
    </>
  );
}

const PAISES: Record<string, string> = { EC: 'Ecuador', PE: 'Perú', CO: 'Colombia', MX: 'México', BR: 'Brasil' };
const nombrePais = (codigo: string) => PAISES[codigo] ?? codigo;

function Contenido({ datos, bajar }: { datos: RespuestaPartners; bajar: (nivel: RespuestaPartners['nivel'], id: string) => void }) {
  const t = datos.total;
  if (!t || t.aprobados === 0) {
    return (
      <p className="rounded-panel border border-borde bg-superficie p-5 text-secundario">
        No hay visitas con estos filtros. Prueba quitando alguno.
      </p>
    );
  }
  const nivel = NIVEL[datos.nivel];
  const primero = datos.lugares[0];
  const tipoMayor = datos.tipos[0];
  const puedeBajar = datos.nivel !== 'sede';

  return (
    <>
      <FilaCifras>
        <Cifra etiqueta="Pagado a partners" valor={fmtUsd(t.pagos)} />
        <Cifra etiqueta="Tarifa promedio por visita" valor={fmtUsdCentavos(t.tarifa_promedio ?? 0)} />
        <Cifra etiqueta="Sedes con visitas" valor={fmtNumero(t.sedes)} />
        <Cifra etiqueta="Partners con visitas" valor={fmtNumero(t.partners)} />
      </FilaCifras>

      <div className="grid gap-10 lg:grid-cols-[3fr_2fr] lg:gap-8">
        <Section
          title={`¿Dónde se usa el beneficio, por ${nivel}?`}
          description={
            puedeBajar
              ? `Check-ins aprobados y pago. Toca un${datos.nivel === 'ciudad' ? 'a' : ''} ${nivel} para bajar de nivel (drill-down).`
              : 'Las 20 sedes con más visitas de la ciudad.'
          }
        >
          <ChartFrame
            summary={
              primero
                ? `${primero.nombre} concentra ${fmtNumero(primero.aprobados)} visitas (${Math.round((primero.aprobados / t.aprobados) * 100)} %) y ${fmtUsd(primero.pagos)} en pagos.`
                : null
            }
            table={
              <Tabla
                caption={`Visitas y pagos por ${nivel}`}
                filas={datos.lugares}
                clave={(l) => l.id}
                columnas={[
                  { titulo: nivel[0]!.toUpperCase() + nivel.slice(1), valor: (l) => l.nombre },
                  { titulo: 'Check-ins', valor: (l) => fmtNumero(l.aprobados), numerica: true },
                  { titulo: 'Pagado', valor: (l) => fmtUsd(l.pagos), numerica: true },
                  { titulo: 'Tarifa promedio', valor: (l) => fmtUsdCentavos(l.tarifa_promedio ?? 0), numerica: true },
                  { titulo: 'Sedes', valor: (l) => fmtNumero(l.sedes), numerica: true },
                ]}
              />
            }
          >
            <BarList
              label={`Check-ins aprobados por ${nivel}`}
              items={datos.lugares.map((l) => ({ id: l.id, label: l.nombre, value: l.aprobados, note: fmtUsd(l.pagos) }))}
              onSelect={puedeBajar ? (id) => bajar(datos.nivel, id) : undefined}
              selectHint={datos.nivel === 'pais' ? 'Ver sus ciudades' : 'Ver sus sedes'}
            />
          </ChartFrame>
        </Section>
        <Section title="¿Qué tipo de partner se usa más?" description="Parte de los check-ins aprobados.">
          <ChartFrame
            summary={
              tipoMayor
                ? `${TIPO[tipoMayor.nombre] ?? tipoMayor.nombre} reúne ${Math.round((tipoMayor.aprobados / t.aprobados) * 100)} % de las visitas.`
                : null
            }
            table={
              <Tabla
                caption="Visitas y pagos por tipo de partner"
                filas={datos.tipos}
                clave={(l) => l.id}
                columnas={[
                  { titulo: 'Tipo', valor: (l) => TIPO[l.nombre] ?? l.nombre },
                  { titulo: 'Check-ins', valor: (l) => fmtNumero(l.aprobados), numerica: true },
                  { titulo: 'Pagado', valor: (l) => fmtUsd(l.pagos), numerica: true },
                  { titulo: 'Tarifa promedio', valor: (l) => fmtUsdCentavos(l.tarifa_promedio ?? 0), numerica: true },
                ]}
              />
            }
          >
            <DonutChart
              label="Check-ins aprobados por tipo de partner"
              format={fmtNumero}
              totalLabel="check-ins"
              items={datos.tipos.map((l) => ({ label: TIPO[l.nombre] ?? l.nombre, value: l.aprobados }))}
            />
          </ChartFrame>
        </Section>
      </div>

      {datos.nivel !== 'sede' ? (
        <Section title="¿Cuáles son las sedes con más visitas?" description="Las 10 primeras con los filtros actuales.">
          <Tabla
            caption="Sedes con más visitas"
            filas={datos.sedes}
            clave={(l) => l.id}
            columnas={[
              { titulo: 'Sede', valor: (l) => l.nombre },
              { titulo: 'Partner', valor: (l) => l.nombre_partner ?? '' },
              { titulo: 'Tipo', valor: (l) => TIPO[l.tipo_partner ?? ''] ?? l.tipo_partner ?? '' },
              { titulo: 'Check-ins', valor: (l) => fmtNumero(l.aprobados), numerica: true },
              { titulo: 'Pagado', valor: (l) => fmtUsd(l.pagos), numerica: true },
            ]}
          />
        </Section>
      ) : null}
    </>
  );
}

/*
 * Cuentas de los gráficos (kit: graficos.html), sin dibujo: las marcas del eje, las porciones de
 * la dona y el nivel de cada celda de cohortes. Puras, para probarlas sin pintar nada.
 */

/**
 * Marcas del eje Y, siempre desde 0, con un paso «redondo» (1, 2, 2,5 o 5 por potencia de 10) y
 * de 3 a 5 marcas por encima del cero. 78 → [0, 20, 40, 60, 80].
 */
export function niceTicks(max: number, target = 4): number[] {
  if (!(max > 0)) return [0, 1];
  const rough = max / target;
  const power = 10 ** Math.floor(Math.log10(rough));
  const step = [1, 2, 2.5, 5, 10].map((f) => f * power).find((s) => s >= rough) ?? 10 * power;
  const ticks: number[] = [];
  for (let value = 0; value < max + step; value += step) {
    ticks.push(Number(value.toPrecision(12)));
    if (value >= max) break;
  }
  return ticks;
}

export interface DonutSlice {
  /** Ángulos en radianes, desde las 12 en el sentido del reloj. */
  start: number;
  end: number;
  /** Porcentaje entero; entre todas suman 100. */
  percent: number;
}

/**
 * Porciones de la dona. Los porcentajes se redondean para que sumen 100 (el resto va a las de
 * mayor decimal), como pide el kit. Sin total, ninguna porción.
 */
export function donutSlices(values: readonly number[]): DonutSlice[] {
  const total = values.reduce((sum, value) => sum + Math.max(0, value), 0);
  if (total <= 0) return [];
  const exact = values.map((value) => (Math.max(0, value) / total) * 100);
  const percents = exact.map(Math.floor);
  let missing = 100 - percents.reduce((sum, value) => sum + value, 0);
  const order = exact
    .map((value, index) => ({ index, rest: value - Math.floor(value) }))
    .sort((a, b) => b.rest - a.rest);
  for (const { index } of order) {
    if (missing <= 0) break;
    percents[index] = (percents[index] ?? 0) + 1;
    missing -= 1;
  }
  let angle = 0;
  return values.map((value, index) => {
    const start = angle;
    angle += (Math.max(0, value) / total) * Math.PI * 2;
    return { start, end: angle, percent: percents[index] ?? 0 };
  });
}

/**
 * Nivel de una celda de cohortes, de 0 (claro) a 5 (oscuro), con los rangos del kit: menos de
 * 20 %, 20–27, 28–34, 35–44, 45–89 y 90 o más (el mes de alta, 100 %). Recibe de 0 a 1.
 */
export function cohortLevel(share: number): 0 | 1 | 2 | 3 | 4 | 5 {
  const percent = Math.round(share * 100);
  if (percent >= 90) return 5;
  if (percent >= 45) return 4;
  if (percent >= 35) return 3;
  if (percent >= 28) return 2;
  if (percent >= 20) return 1;
  return 0;
}

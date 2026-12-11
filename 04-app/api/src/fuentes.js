// Navegación de agregados: cada consulta mensual lee la vista materializada si los filtros
// activos caben en ella (unos miles de filas) y, si no, el detalle de bi.vw_* con las mismas
// columnas (cientos de miles). Las consultas de arriba no cambian: solo cambia el FROM.
import { COLUMNAS } from './filtros.js';

/** ¿Todos los filtros activos existen en la vista materializada? */
const cabe = (f, columnasMv) =>
    Object.keys(COLUMNAS.checkin)
        .concat(Object.keys(COLUMNAS.cobro))
        .every((filtro) => f[filtro] === null || filtro in columnasMv);

/** Check-ins por mes: columnas anio, trimestre, mes, anio_mes, checkins, aprobados, rechazados, pagos_partner_usd. */
export function checkinsMensuales(f) {
    if (cabe(f, COLUMNAS.mvCheckin)) {
        return { from: 'bi.mv_checkins_mensuales', columnas: COLUMNAS.mvCheckin, agregada: true };
    }
    return {
        from: `(SELECT anio, trimestre, mes, anio_mes, pais_codigo, tipo_partner, plan_codigo,
                       modalidad_facturacion, empresa_id,
                       1 AS checkins, es_aprobado AS aprobados,
                       CASE WHEN estado = 'RECHAZADO' THEN 1 ELSE 0 END AS rechazados,
                       importe_partner_usd AS pagos_partner_usd
                FROM bi.vw_checkin) AS detalle`,
        columnas: COLUMNAS.checkin,
        agregada: false,
    };
}

/** Cobros por mes: columnas anio, trimestre, mes, anio_mes, cobros, ingreso_total_usd… */
export function cobrosMensuales(f) {
    if (cabe(f, COLUMNAS.mvCobro)) {
        return { from: 'bi.mv_cobros_mensuales', columnas: COLUMNAS.mvCobro, agregada: true };
    }
    return {
        from: `(SELECT anio, trimestre, mes, anio_mes, plan_codigo, modalidad_facturacion, empresa_id,
                       1 AS cobros, es_aprobado AS cobros_aprobados,
                       importe_usuario_usd, subsidio_empresa_usd, ingreso_total_usd
                FROM bi.vw_cobro) AS detalle`,
        columnas: COLUMNAS.cobro,
        agregada: false,
    };
}

/** Aprobados por día de la semana y hora (mapa de calor). */
export function checkinsDiaHora(f) {
    if (cabe(f, COLUMNAS.mvDiaHora)) {
        return { from: 'bi.mv_checkins_dia_hora', columnas: COLUMNAS.mvDiaHora, agregada: true };
    }
    return {
        from: `(SELECT anio_mes, dia_semana, hora, pais_codigo, tipo_partner, plan_codigo,
                       modalidad_facturacion, empresa_id, es_aprobado AS aprobados
                FROM bi.vw_checkin) AS detalle`,
        columnas: COLUMNAS.checkin,
        agregada: false,
    };
}

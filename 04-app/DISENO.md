# Diseño de la aplicación

La app es una herramienta de trabajo para la gerencia de Wellhub: primero se tiene que entender
dónde está cada cifra y después notar el estilo. Usa el sistema de diseño p4p (tokens en
`web/src/ui/theme.css`).

## Principios

1. **Papel y grafito.** Fondo `fondo` (papel), tarjetas `superficie`, texto `texto`. El
   bermellón (`foco`, `seleccion-marca`, `acento-texto`) es escaso: foco del teclado, pestaña
   activa y alguna cifra destacada.
2. **Cada gráfico dice su hallazgo.** Encima del dibujo va una frase que lo resume
   ("Los check-ins subieron 8 % frente al año anterior") y debajo, a un clic, la tabla con los
   mismos números (`ChartFrame`).
3. **El color nunca va solo.** Las comparaciones se dicen con palabras ("Subió 1 200 frente a
   …"); la segunda línea de un gráfico va con rayas, además de otro color.
4. **Agrupar con espacio.** Secciones con título y una línea de ayuda; nunca una tarjeta dentro
   de otra.
5. **Las cifras con ancho fijo** (`tabular-nums`) para que las columnas se alineen.

## Letra

- Mona Sans (variable) para todo el panel; títulos un poco más anchos (`font-stretch: 104%`).
- IBM Plex Mono para códigos y cifras con unidad cuando haga falta.
- Escala: 12 · 13 · 14 · 15 · 16 · 20 · 24 · 28 · 32 px.

## Paleta de los gráficos

| Serie | Token | Uso |
|---|---|---|
| 1 | `grafico-1` (grafito) | La serie principal: el período elegido |
| 2 | `grafico-2` (bermellón, con rayas) | La comparación: el año anterior o la segunda medida |
| 3 a 6 | `grafico-3…6` | Categorías (tipos de partner, planes) en la dona |
| Escala | `dato-gris-1…7` | Mapa de calor día × hora, con el número escrito en la celda |

## Estructura de la pantalla

```
┌──────────────────────────────────────────────────────────────┐
│ Wellhub · Panel de gerencia                 Datos al 30 nov  │  banda grafito
├──────────────────────────────────────────────────────────────┤
│ Resumen  Tendencias  Empresas  Partners  Planes  Clases  Val.│  pestañas
├──────────────────────────────────────────────────────────────┤
│ Período [Últimos 12 meses ▾]  País [Todos ▾]  Tipo [Todos ▾] │  filtros comunes
├──────────────────────────────────────────────────────────────┤
│  título de la pantalla + pregunta que responde               │
│  cifras clave (KPI) en una fila                              │
│  gráficos con su hallazgo y su tabla                         │
└──────────────────────────────────────────────────────────────┘
```

Los filtros viven en la dirección (`?periodo=2025&pais=EC`): se pueden compartir y el botón
Atrás deshace el último cambio.

## Pantallas

| Pantalla | Pregunta que responde | Piezas |
|---|---|---|
| Resumen | ¿Cómo va el negocio en el período? | 6 cifras con comparación contra el año anterior; check-ins por mes (este período y el anterior); ingresos contra pagos a partners por mes |
| Tendencias | ¿Cuándo se usa el beneficio? | Líneas con drill-down año → trimestre → mes; mapa de calor día × hora |
| Empresas | ¿Qué empresas aprovechan el beneficio? | Barras top 10; uso por modalidad y por rango de subsidio; tabla de ingresos por empresa |
| Partners y sedes | ¿Dónde se usa y cuánto pagamos? | Barras por tipo de partner y por ciudad (roll-up país → ciudad → sede); top sedes; tarifa promedio |
| Planes | ¿Qué plan rinde más? | Dona de usuarios por plan; barras de check-ins por usuario; costo por visita contra cobro |
| Clases y reservas | ¿Qué clases se llenan o se cancelan? | Barras por categoría; tasas de cancelación y asistencia; ocupación; anticipación promedio |
| Validación | ¿Cuántos check-ins se rechazan y por qué? | Barras apiladas por método; distancia promedio; minutos hasta la confirmación |

## Estados

- **Cargando:** esqueleto del mismo alto que el gráfico, para que nada salte.
- **Sin datos:** dice qué falta y ofrece quitar los filtros.
- **Error:** dice qué pasó y ofrece reintentar.

## Decisiones

- **Gráficos en SVG propio** en lugar de una librería (Recharts, ECharts): siguen los tokens sin
  configuración extra, pesan poco y cada uno trae su texto alternativo y su tabla.
- **Ingresos sin filtro de sede:** `fact_cobro` no tiene sede (un cobro es de la suscripción,
  no de una visita). Con un filtro de país o tipo de partner, las cifras de ingresos y margen lo
  avisan en lugar de mostrar un número engañoso.

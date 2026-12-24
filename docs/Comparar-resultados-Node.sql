/* Resultados del planificador Node (Proyecto Victor) para compararlos con los de BC.
   SQL Server, solo lectura. Guarde cada resultado como hoja de Excel con el nombre que pone delante.
   En BC: «Previsiones semanales» y «Plan» → Abrir en Excel, recalculados el mismo día que Node
   (las dos fechas de cálculo salen en la última columna). Semanas ISO en los dos lados.
   Columnas tomadas de modules/planning y modules/mps (planning.prevision_semanal y
   planning.plan_semanal). */

-- Semana ISO de hoy (AAAASS): solo se comparan la semana en curso y las siguientes.
DECLARE @Hoy date = CAST(GETDATE() AS date);
DECLARE @Jueves date = DATEADD(day, 3 - (DATEPART(weekday, @Hoy) + @@DATEFIRST - 2) % 7, @Hoy);
DECLARE @Desde int = YEAR(@Jueves) * 100 + DATEPART(ISO_WEEK, @Hoy);

-- 1. PrevisionNode → BC «Previsiones semanales» (PLF Prevision Semanal)
--    cantidad_baseline_and = Base propia · cantidad_and = Previsión propia
--    cantidad_baseline_dt  = Base DT     · cantidad_dt  = Previsión DT · Total = Previsión
SELECT  p.codigo                                   AS [No],
        ps.anio                                    AS [Anio ISO],
        ps.semana                                  AS [Semana ISO],
        ps.cantidad_baseline_and                   AS [Base propia],
        ps.cantidad_and                            AS [Prevision propia],
        ps.cantidad_baseline_dt                    AS [Base DT],
        ps.cantidad_dt                             AS [Prevision DT],
        ISNULL(ps.cantidad_and, 0) + ISNULL(ps.cantidad_dt, 0) AS [Prevision],
        ps.baseline_calculada_en                   AS [Calculada el]
FROM    planning.prevision_semanal ps
JOIN    master.producto p ON p.id = ps.producto_id
WHERE   ps.anio * 100 + ps.semana >= @Desde
ORDER BY p.codigo, ps.anio, ps.semana;

-- 2. PlanNode → BC «Plan» (PLF Plan Semanal)
--    stock_proyectado_inicio_botellas = Existencias inicio · fabricacion_imputada_botellas = Imputada
--    fabricacion_propuesta_botellas   = Propuesta · fab_propuesta_cancelada = Propuesta cancelada
--    bajo_pedido_efectivo             = Política bajo pedido
SELECT  p.codigo                                   AS [No],
        pl.anio                                    AS [Anio ISO],
        pl.semana                                  AS [Semana ISO],
        pl.stock_proyectado_inicio_botellas        AS [Existencias inicio],
        pl.fabricacion_imputada_botellas           AS [Imputada],
        pl.fabricacion_propuesta_botellas          AS [Propuesta],
        pl.fab_propuesta_cancelada                 AS [Propuesta cancelada],
        pl.bajo_pedido_efectivo                    AS [Bajo pedido],
        pl.fecha_calculo                           AS [Calculado el]
FROM    planning.plan_semanal pl
JOIN    master.producto p ON p.id = pl.producto_id
WHERE   pl.anio * 100 + pl.semana >= @Desde
ORDER BY p.codigo, pl.anio, pl.semana;

/* Configuración del planificador Node (Proyecto Victor) que no está en los Excel importados.
   SQL Server, solo lectura. Cada SELECT es un resultado: guárdelo como hoja de Excel con el
   nombre que pone delante (clic derecho en el resultado → Guardar resultados como, o copiar con
   cabeceras y pegar en Excel).
   Tablas y columnas tomadas de las consultas de F:\Proyecto Victor\modules (config/lineas-datos.js,
   planning/secuenciador-orchestrator.js, config/parametros.js, mps/mps-repository.js). */

-- 1. FormatoProducto: formato de cada producto. El código de formato en BC es el id con 3 cifras.
SELECT  p.codigo                          AS [No],
        FORMAT(f.id, '000')               AS [Formato],
        f.nombre                          AS [Nombre formato]
FROM    master.producto p
JOIN    config.formato  f ON f.id = p.formato_id
ORDER BY p.codigo;

-- 2. Lineas: van a recursos de BC de tipo Máquina (código de 3 caracteres como máximo).
SELECT  l.codigo      AS [Codigo],
        l.nombre      AS [Nombre],
        l.tipo        AS [Tipo],
        l.es_activa   AS [Activa],
        l.descripcion AS [Descripcion]
FROM    config.linea l
ORDER BY l.codigo;

-- 3. Parametros: todos (capacidad por día, cambios y limpieza, secuenciación, horizonte, previsión).
--    Los que usa el planificador nuevo:
--      capacidad_dia_1_min … capacidad_dia_7_min (lunes … domingo) → «Capacidad del recurso» de cada línea
--        (en horas). Qué días se trabaja lo dice el calendario de BC, no estos minutos.
--      horizonte_plan_semanas, buffer_capacidad_pct, ventana_semanas_busqueda,
--      permitir_bloque_partido_si_urgencia, cambio_formato_completo_h, limpieza_heuristica_default_h,
--      peso_* (categoría secuenciacion), demanda_* (categoría prevision_demanda)
--      politica_default_ta_cm / _ta_cf / _tb_cm / _tb_cf → valores por defecto de la configuración:
--        stock de seguridad T. alta / fabricar para T. alta / stock de seguridad T. baja /
--        fabricar para T. baja (semanas). Los usa el formato que tiene 0 o vacío en los suyos
--        (config.formato.stock_seg_temp_alta, stock_cobert_temp_alta, stock_seg_temp_baja,
--        stock_cobert_temp_baja, que ya vienen en el Excel PLN-FORMATOS).
SELECT  pa.categoria AS [Categoria],
        pa.clave     AS [Clave],
        pa.valor     AS [Valor]
FROM    config.parametro pa
ORDER BY pa.categoria, pa.clave;

-- 4. Temporadas: temporada alta o baja de cada semana del año.
SELECT  ct.semana    AS [Semana],
        ct.temporada AS [Temporada]
FROM    config.calendario_temporada ct
ORDER BY ct.semana;

-- 5. Calendario: festivos y días especiales de Node, SOLO PARA COMPARAR. El planificador usa el
--    calendario de BC (el calendario base del almacén de la configuración o, si no tiene, el de la
--    empresa, con sus cambios). Si un día no coincide, se corrige en el calendario base de BC
--    (Calendarios base → Cambios del calendario), no en el planificador. Semana Santa de todos los
--    años de historia incluida.
SELECT  CONVERT(CHAR(10), cl.fecha, 23) AS [Fecha],
        cl.tipo                         AS [Tipo],
        cl.descripcion                  AS [Descripcion]
FROM    config.calendario_laboral cl
ORDER BY cl.fecha;

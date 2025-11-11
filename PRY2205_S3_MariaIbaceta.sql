
-- ============================================================================
-- PRY2205_S3_Actividad.sql
-- Semana 3 - Consulta de Bases de Datos
-- "Aplicando funciones de agrupación"
--
-- NOTAS:
-- - Este script asume que ya ejecutaste:
--     1) script_crea_usuario.sql  (usuario PRY2205_S3)
--     2) PRY2205_Exp1_S3_CreaEsquemaPoblado.sql  (crea y puebla tablas)
-- - Se utilizan variables de sustitución:
--     &RENTA_MINIMA, &RENTA_MAXIMA, &SUELDO_PROMEDIO_MINIMO
-- - Se evita la cláusula WITH (según requerimiento).
-- - Se redondean valores a enteros cuando corresponde.
-- - Salidas ordenadas y con alias/formatos según lo solicitado.
-- - Si los nombres/columnas reales difieren, ajusta las secciones marcadas.
-- ============================================================================

-- Opcional: ajustar configuración de salida en SQL*Plus/SQLcl/SQL Developer
SET PAGESIZE 200
SET LINESIZE 200
SET TAB OFF
SET VERIFY OFF
SET FEEDBACK ON
SET NUMFORMAT 999G999G999D00

PROMPT ============================================================
PROMPT ==============  Función utilitaria: FORMATEA_RUT  ==========
PROMPT ============================================================
-- Esta función recibe:
--   p_rut: puede ser solo el número (sin dígito verificador) o el rut completo con guion
--   p_dv : dígito verificador opcional; si viene NULL y p_rut ya trae guion, se respeta tal formato
-- Retorna RUT con puntos y guion. Se asume RUT chileno estándar.
CREATE OR REPLACE FUNCTION formatea_rut(p_rut IN VARCHAR2, p_dv IN VARCHAR2 DEFAULT NULL)
RETURN VARCHAR2
IS
  v_num VARCHAR2(32);
  v_dv  VARCHAR2(2);
  v_raw VARCHAR2(64);
  v_len PLS_INTEGER;
  v_out VARCHAR2(64);
BEGIN
  v_raw := TRIM(p_rut);
  -- Si ya viene con guion, separar:
  IF INSTR(v_raw, '-') > 0 THEN
    v_num := REGEXP_SUBSTR(v_raw, '^[0-9]+');
    v_dv  := REGEXP_SUBSTR(v_raw, '[0-9kK]$');
  ELSE
    v_num := REGEXP_REPLACE(v_raw, '[^0-9]', '');
    v_dv  := NVL(TRIM(p_dv), '');
  END IF;

  v_num := NVL(v_num, '');
  v_dv  := NVL(v_dv, '');

  -- Inserta puntos cada 3 desde la derecha
  v_len := LENGTH(v_num);
  WHILE v_len > 3 LOOP
    v_out := '.' || SUBSTR(v_num, v_len-2, 3) || NVL(v_out, '');
    v_len := v_len - 3;
  END LOOP;
  v_out := SUBSTR(v_num, 1, v_len) || NVL(v_out, '');

  IF v_dv IS NOT NULL AND v_dv <> '' THEN
    RETURN v_out || '-' || UPPER(v_dv);
  ELSE
    -- Si no hay DV, retorna sin DV
    RETURN v_out;
  END IF;
END;
/
SHOW ERRORS

PROMPT ============================================================
PROMPT ===============     CASO 1: CLIENTES       =================
PROMPT ============================================================
-- Listado de Clientes con Rango de Renta.
-- Reglas clave:
--  - Filtrar renta entre &RENTA_MINIMA y &RENTA_MAXIMA (paramétrico).
--  - Mostrar solo clientes con celular registrado (no nulo).
--  - RUT con puntos y guion.
--  - Clasificación de TRAMO según renta.
--  - Orden por nombre completo ascendente.
--  - Redondeos a enteros cuando aplique.
--
-- *** AJUSTAR NOMBRES DE TABLA/COLUMNAS SI EL ESQUEMA DIFERE: ***
-- Se asume tabla: CLIENTES
-- Columnas sugeridas: RUT_NUM (o RUT), DV, NOMBRE, APELLIDO_PATERNO, APELLIDO_MATERNO, RENTA, CELULAR
-- Si tu esquema usa otros nombres, reemplázalos en la consulta.

PROMPT === Ingrese RENTA_MINIMA (ej: 190000) y RENTA_MAXIMA (ej: 1200000) ===

COLUMN "RUT CLIENTE" FORMAT A16
COLUMN "NOMBRE COMPLETO" FORMAT A50
COLUMN "CELULAR" FORMAT A14
COLUMN "RENTA ($)" FORMAT A18
COLUMN "TRAMO" FORMAT A10

SELECT
  formatea_rut(
    -- intenta usar RUT_NUM (numérico o string); si no existe y tienes RUT ya con DV, usa esa columna
    TO_CHAR(/* RUT_NUM */ RUT),     -- <--- AJUSTAR AQUÍ si tu columna es distinta
    /* DV */ NULL                   -- <--- Si tienes DV por separado, reemplaza NULL por DV
  )                             AS "RUT CLIENTE",
  INITCAP(
    TRIM(
      NVL(/* NOMBRE */ NOMBRE, '') || ' ' ||
      NVL(/* APELLIDO_PATERNO */ APELLIDO_PATERNO, '') || ' ' ||
      NVL(/* APELLIDO_MATERNO */ APELLIDO_MATERNO, '')
    )
  )                             AS "NOMBRE COMPLETO",
  /* CELULAR */ CELULAR         AS "CELULAR",
  TO_CHAR(ROUND(NVL(/* RENTA */ RENTA,0)),'$999G999G999') AS "RENTA ($)",
  CASE
    WHEN NVL(/* RENTA */ RENTA,0) > 500000 THEN 'TRAMO 1'
    WHEN NVL(/* RENTA */ RENTA,0) BETWEEN 400000 AND 500000 THEN 'TRAMO 2'
    WHEN NVL(/* RENTA */ RENTA,0) BETWEEN 200000 AND 399999 THEN 'TRAMO 3'
    ELSE 'TRAMO 4'
  END                           AS "TRAMO"
FROM
  /* CLIENTES */ CLIENTES
WHERE
  /* CELULAR */ CELULAR IS NOT NULL
  AND NVL(/* RENTA */ RENTA,0) BETWEEN &RENTA_MINIMA AND &RENTA_MAXIMA
ORDER BY
  "NOMBRE COMPLETO" ASC
;

PROMPT ============================================================
PROMPT ===============     CASO 2: EMPLEADOS      =================
PROMPT ============================================================
-- Sueldo Promedio por Categoría de Empleado (y Sucursal).
-- Reglas clave:
--  - Agrupar por categoría y sucursal (códigos a descripciones).
--  - Contar cantidad de empleados y calcular sueldo promedio.
--  - Filtrar por sueldo promedio mínimo &SUELDO_PROMEDIO_MINIMO.
--  - Formatear dinero con $ y separador de miles.
--  - Ordenar por sueldo promedio desc.
--
-- *** AJUSTAR NOMBRES DE TABLA/COLUMNAS SI EL ESQUEMA DIFERE: ***
-- Tabla: EMPLEADOS (o similar)
-- Columnas: CATEGORIA_COD (1,2,3,4), SUCURSAL_COD (10,20,30,40), SUELDO

PROMPT === Ingrese SUELDO_PROMEDIO_MINIMO (ej: 1100000) ===

COLUMN "CATEGORIA" FORMAT A26
COLUMN "SUCURSAL"  FORMAT A26
COLUMN "CANT. EMP." FORMAT 9999
COLUMN "SUELDO PROMEDIO" FORMAT A18

SELECT
  CASE NVL(/* CATEGORIA_COD */ CATEGORIA_COD, 0)
    WHEN 1 THEN 'Gerente'
    WHEN 2 THEN 'Supervisor'
    WHEN 3 THEN 'Ejecutivo de Arriendo'
    WHEN 4 THEN 'Auxiliar'
    ELSE 'Sin Categoría'
  END                                      AS "CATEGORIA",
  CASE NVL(/* SUCURSAL_COD */ SUCURSAL_COD, 0)
    WHEN 10 THEN 'Sucursal Las Condes'
    WHEN 20 THEN 'Sucursal Santiago Centro'
    WHEN 30 THEN 'Sucursal Providencia'
    WHEN 40 THEN 'Sucursal Vitacura'
    ELSE 'Sucursal N/D'
  END                                      AS "SUCURSAL",
  COUNT(*)                                 AS "CANT. EMP.",
  TO_CHAR(ROUND(AVG(NVL(/* SUELDO */ SUELDO,0))),'$999G999G999') AS "SUELDO PROMEDIO"
FROM
  /* EMPLEADOS */ EMPLEADOS
GROUP BY
  CASE NVL(/* CATEGORIA_COD */ CATEGORIA_COD, 0)
    WHEN 1 THEN 'Gerente'
    WHEN 2 THEN 'Supervisor'
    WHEN 3 THEN 'Ejecutivo de Arriendo'
    WHEN 4 THEN 'Auxiliar'
    ELSE 'Sin Categoría'
  END,
  CASE NVL(/* SUCURSAL_COD */ SUCURSAL_COD, 0)
    WHEN 10 THEN 'Sucursal Las Condes'
    WHEN 20 THEN 'Sucursal Santiago Centro'
    WHEN 30 THEN 'Sucursal Providencia'
    WHEN 40 THEN 'Sucursal Vitacura'
    ELSE 'Sucursal N/D'
  END
HAVING
  ROUND(AVG(NVL(/* SUELDO */ SUELDO,0))) > &SUELDO_PROMEDIO_MINIMO
ORDER BY
  ROUND(AVG(NVL(/* SUELDO */ SUELDO,0))) DESC
;

PROMPT ============================================================
PROMPT ============  CASO 3: PROPIEDADES/ARRIENDOS  ==============
PROMPT ============================================================
-- Arriendo Promedio por Tipo de Propiedad.
-- Reglas clave:
--  - Agrupar por tipo (código -> descripción).
--  - Indicadores: total propiedades, promedio de arriendo, promedio de superficie,
--    y promedio de arriendo por m2 (usando monto/superficie por registro).
--  - Clasificar por tramo en base al arriendo promedio por m2:
--      < 5000 => 'Económico'
--      5000 - 10000 => 'Medio'
--      > 10000 => 'Alto'
--  - Mostrar solo tipos con promedio de arriendo por m2 > 1000 (HAVING).
--  - Ordenar por arriendo por m2 desc.
--
-- *** AJUSTAR NOMBRES DE TABLA/COLUMNAS SI EL ESQUEMA DIFERE: ***
-- Tabla: PROPIEDADES (o similar)
-- Columnas: TIPO_COD (A,B,C,D,E), VALOR_ARRIENDO, SUPERFICIE_M2

COLUMN "TIPO PROPIEDAD" FORMAT A20
COLUMN "TOTAL" FORMAT 9999
COLUMN "ARRIENDO PROM. ($)" FORMAT A18
COLUMN "SUPERF. PROM. (m2)" FORMAT A18
COLUMN "ARRIENDO PROM. x m2 ($/m2)" FORMAT A24
COLUMN "CLASIFICACION" FORMAT A12

SELECT
  CASE UPPER(NVL(/* TIPO_COD */ TIPO_COD,'?'))
    WHEN 'A' THEN 'CASA'
    WHEN 'B' THEN 'DEPARTAMENTO'
    WHEN 'C' THEN 'LOCAL'
    WHEN 'D' THEN 'PARCELA SIN CASA'
    WHEN 'E' THEN 'PARCELA CON CASA'
    ELSE 'TIPO N/D'
  END                                                        AS "TIPO PROPIEDAD",
  COUNT(*)                                                   AS "TOTAL",
  TO_CHAR(ROUND(AVG(NVL(/* VALOR_ARRIENDO */ VALOR_ARRIENDO,0))),'$999G999G999') AS "ARRIENDO PROM. ($)",
  TO_CHAR(ROUND(AVG(NVL(/* SUPERFICIE_M2 */ SUPERFICIE_M2,0))),'999G999')         AS "SUPERF. PROM. (m2)",
  TO_CHAR(ROUND(AVG(
      CASE WHEN NVL(/* SUPERFICIE_M2 */ SUPERFICIE_M2,0) > 0
           THEN NVL(/* VALOR_ARRIENDO */ VALOR_ARRIENDO,0) / /* SUPERFICIE_M2 */ SUPERFICIE_M2
           ELSE NULL
      END
  )),'$999G999G999')                                         AS "ARRIENDO PROM. x m2 ($/m2)",
  CASE
    WHEN ROUND(AVG(
           CASE WHEN NVL(/* SUPERFICIE_M2 */ SUPERFICIE_M2,0) > 0
                THEN NVL(/* VALOR_ARRIENDO */ VALOR_ARRIENDO,0) / /* SUPERFICIE_M2 */ SUPERFICIE_M2
                ELSE NULL
           END
         )) < 5000 THEN 'Económico'
    WHEN ROUND(AVG(
           CASE WHEN NVL(/* SUPERFICIE_M2 */ SUPERFICIE_M2,0) > 0
                THEN NVL(/* VALOR_ARRIENDO */ VALOR_ARRIENDO,0) / /* SUPERFICIE_M2 */ SUPERFICIE_M2
                ELSE NULL
           END
         )) BETWEEN 5000 AND 10000 THEN 'Medio'
    ELSE 'Alto'
  END                                                        AS "CLASIFICACION"
FROM
  /* PROPIEDADES */ PROPIEDADES
GROUP BY
  CASE UPPER(NVL(/* TIPO_COD */ TIPO_COD,'?'))
    WHEN 'A' THEN 'CASA'
    WHEN 'B' THEN 'DEPARTAMENTO'
    WHEN 'C' THEN 'LOCAL'
    WHEN 'D' THEN 'PARCELA SIN CASA'
    WHEN 'E' THEN 'PARCELA CON CASA'
    ELSE 'TIPO N/D'
  END
HAVING
  ROUND(AVG(
      CASE WHEN NVL(/* SUPERFICIE_M2 */ SUPERFICIE_M2,0) > 0
           THEN NVL(/* VALOR_ARRIENDO */ VALOR_ARRIENDO,0) / /* SUPERFICIE_M2 */ SUPERFICIE_M2
           ELSE NULL
      END
  )) > 1000
ORDER BY
  ROUND(AVG(
      CASE WHEN NVL(/* SUPERFICIE_M2 */ SUPERFICIE_M2,0) > 0
           THEN NVL(/* VALOR_ARRIENDO */ VALOR_ARRIENDO,0) / /* SUPERFICIE_M2 */ SUPERFICIE_M2
           ELSE NULL
      END
  )) DESC
;

PROMPT ============================================================
PROMPT ===================  FIN DEL SCRIPT  =======================
PROMPT ============================================================


-- ============================================================================
-- PRY2205_S3_MariaIbaceta.sql  (VERSIÓN AJUSTADA AL ESQUEMA "forma C")
-- Semana 3 - Consulta de Bases de Datos | Aplicando funciones de agrupación
-- Basado en: PRY2205_Exp1_S3_CreaEsquemaPoblado (forma C).SQL
-- Tablas y columnas utilizadas según el script de esquema:
--   CLIENTE(numrut_cli, dvrut_cli, appaterno_cli, apmaterno_cli, nombre_cli, celular_cli, renta_cli)
--   EMPLEADO(sueldo_emp, id_categoria_emp, id_sucursal, ...)
--   PROPIEDAD(id_tipo_propiedad, valor_arriendo, superficie, ...)
-- ============================================================================

SET PAGESIZE 200
SET LINESIZE 200
SET TAB OFF
SET VERIFY OFF
SET FEEDBACK ON
SET NUMFORMAT 999G999G999D00

PROMPT ============================================================
PROMPT ==============  Función utilitaria: FORMATEA_RUT  ==========
PROMPT ============================================================
CREATE OR REPLACE FUNCTION formatea_rut(p_rut IN VARCHAR2, p_dv IN VARCHAR2)
RETURN VARCHAR2
IS
  v_num VARCHAR2(32);
  v_dv  VARCHAR2(2);
  v_len PLS_INTEGER;
  v_out VARCHAR2(64);
BEGIN
  v_num := REGEXP_REPLACE(TRIM(p_rut), '[^0-9]', '');
  v_dv  := NVL(TRIM(p_dv), '');

  v_len := LENGTH(v_num);
  WHILE v_len > 3 LOOP
    v_out := '.' || SUBSTR(v_num, v_len-2, 3) || NVL(v_out, '');
    v_len := v_len - 3;
  END LOOP;
  v_out := SUBSTR(v_num, 1, v_len) || NVL(v_out, '');

  IF v_dv IS NOT NULL AND v_dv <> '' THEN
    RETURN v_out || '-' || UPPER(v_dv);
  ELSE
    RETURN v_out;
  END IF;
END;
/
SHOW ERRORS

PROMPT ============================================================
PROMPT ===============     CASO 1: CLIENTES       =================
PROMPT ============================================================
-- Listado de Clientes con Rango de Renta.
-- Reglas:
--  - Filtrar renta_cli entre &RENTA_MINIMA y &RENTA_MAXIMA (paramétrico).
--  - Mostrar solo clientes con celular_cli no nulo.
--  - RUT con puntos y guion (numrut_cli + dvrut_cli).
--  - Clasificación TRAMO según renta.
--  - Orden por nombre completo ascendente.
--  - Redondear a enteros cuando corresponde.

PROMPT === Ingrese RENTA_MINIMA (ej: 190000) y RENTA_MAXIMA (ej: 1200000) ===

COLUMN "RUT CLIENTE" FORMAT A16
COLUMN "NOMBRE COMPLETO" FORMAT A50
COLUMN "CELULAR" FORMAT A14
COLUMN "RENTA ($)" FORMAT A18
COLUMN "TRAMO" FORMAT A10

SELECT
  formatea_rut(TO_CHAR(numrut_cli), dvrut_cli)              AS "RUT CLIENTE",
  INITCAP(TRIM(nombre_cli||' '||appaterno_cli||' '||apmaterno_cli)) AS "NOMBRE COMPLETO",
  celular_cli                                                AS "CELULAR",
  TO_CHAR(ROUND(NVL(renta_cli,0)),'$999G999G999')            AS "RENTA ($)",
  CASE
    WHEN NVL(renta_cli,0) > 500000 THEN 'TRAMO 1'
    WHEN NVL(renta_cli,0) BETWEEN 400000 AND 500000 THEN 'TRAMO 2'
    WHEN NVL(renta_cli,0) BETWEEN 200000 AND 399999 THEN 'TRAMO 3'
    ELSE 'TRAMO 4'
  END                                                       AS "TRAMO"
FROM
  cliente
WHERE
  celular_cli IS NOT NULL
  AND NVL(renta_cli,0) BETWEEN &RENTA_MINIMA AND &RENTA_MAXIMA
ORDER BY
  "NOMBRE COMPLETO" ASC
;

PROMPT ============================================================
PROMPT ===============     CASO 2: EMPLEADOS      =================
PROMPT ============================================================
-- Sueldo Promedio por Categoría y Sucursal.
--  - Agrupar por id_categoria_emp e id_sucursal (mapeados a descripciones).
--  - Filtrar por sueldo promedio mínimo &SUELDO_PROMEDIO_MINIMO.
--  - Formatear dinero con $ y separador de miles.
--  - Ordenar por sueldo promedio desc.

PROMPT === Ingrese SUELDO_PROMEDIO_MINIMO (ej: 1100000) ===

COLUMN "CATEGORIA" FORMAT A26
COLUMN "SUCURSAL"  FORMAT A26
COLUMN "CANT. EMP." FORMAT 9999
COLUMN "SUELDO PROMEDIO" FORMAT A18

SELECT
  CASE NVL(id_categoria_emp,0)
    WHEN 1 THEN 'Gerente'
    WHEN 2 THEN 'Supervisor'
    WHEN 3 THEN 'Ejecutivo de Arriendo'
    WHEN 4 THEN 'Auxiliar'
    ELSE 'Sin Categoría'
  END                                      AS "CATEGORIA",
  CASE NVL(id_sucursal,0)
    WHEN 10 THEN 'Sucursal Las Condes'
    WHEN 20 THEN 'Sucursal Santiago Centro'
    WHEN 30 THEN 'Sucursal Providencia'
    WHEN 40 THEN 'Sucursal Vitacura'
    ELSE 'Sucursal N/D'
  END                                      AS "SUCURSAL",
  COUNT(*)                                 AS "CANT. EMP.",
  TO_CHAR(ROUND(AVG(NVL(sueldo_emp,0))),'$999G999G999') AS "SUELDO PROMEDIO"
FROM
  empleado
GROUP BY
  CASE NVL(id_categoria_emp,0)
    WHEN 1 THEN 'Gerente'
    WHEN 2 THEN 'Supervisor'
    WHEN 3 THEN 'Ejecutivo de Arriendo'
    WHEN 4 THEN 'Auxiliar'
    ELSE 'Sin Categoría'
  END,
  CASE NVL(id_sucursal,0)
    WHEN 10 THEN 'Sucursal Las Condes'
    WHEN 20 THEN 'Sucursal Santiago Centro'
    WHEN 30 THEN 'Sucursal Providencia'
    WHEN 40 THEN 'Sucursal Vitacura'
    ELSE 'Sucursal N/D'
  END
HAVING
  ROUND(AVG(NVL(sueldo_emp,0))) > &SUELDO_PROMEDIO_MINIMO
ORDER BY
  ROUND(AVG(NVL(sueldo_emp,0))) DESC
;

PROMPT ============================================================
PROMPT ============  CASO 3: PROPIEDADES/ARRIENDOS  ==============
PROMPT ============================================================
-- Arriendo Promedio por Tipo de Propiedad.
--  - Indicadores: total propiedades, promedio valor_arriendo, promedio superficie,
--    y promedio de arriendo por m2 (valor_arriendo/superficie por registro).
--  - Clasificación:
--      < 5000 => 'Económico'
--      5000 - 10000 => 'Medio'
--      > 10000 => 'Alto'
--  - Mostrar solo tipos con promedio de arriendo por m2 > 1000 (HAVING).
--  - Ordenar por arriendo por m2 desc.

COLUMN "TIPO PROPIEDAD" FORMAT A20
COLUMN "TOTAL" FORMAT 9999
COLUMN "ARRIENDO PROM. ($)" FORMAT A18
COLUMN "SUPERF. PROM. (m2)" FORMAT A18
COLUMN "ARRIENDO PROM. x m2 ($/m2)" FORMAT A24
COLUMN "CLASIFICACION" FORMAT A12

SELECT
  CASE UPPER(NVL(id_tipo_propiedad,'?'))
    WHEN 'A' THEN 'CASA'
    WHEN 'B' THEN 'DEPARTAMENTO'
    WHEN 'C' THEN 'LOCAL'
    WHEN 'D' THEN 'PARCELA SIN CASA'
    WHEN 'E' THEN 'PARCELA CON CASA'
    ELSE 'TIPO N/D'
  END                                                        AS "TIPO PROPIEDAD",
  COUNT(*)                                                   AS "TOTAL",
  TO_CHAR(ROUND(AVG(NVL(valor_arriendo,0))),'$999G999G999')  AS "ARRIENDO PROM. ($)",
  TO_CHAR(ROUND(AVG(NVL(superficie,0))),'999G999')           AS "SUPERF. PROM. (m2)",
  TO_CHAR(ROUND(AVG(
      CASE WHEN NVL(superficie,0) > 0
           THEN NVL(valor_arriendo,0) / superficie
           ELSE NULL
      END
  )),'$999G999G999')                                         AS "ARRIENDO PROM. x m2 ($/m2)",
  CASE
    WHEN ROUND(AVG(
           CASE WHEN NVL(superficie,0) > 0
                THEN NVL(valor_arriendo,0) / superficie
                ELSE NULL
           END
         )) < 5000 THEN 'Económico'
    WHEN ROUND(AVG(
           CASE WHEN NVL(superficie,0) > 0
                THEN NVL(valor_arriendo,0) / superficie
                ELSE NULL
           END
         )) BETWEEN 5000 AND 10000 THEN 'Medio'
    ELSE 'Alto'
  END                                                        AS "CLASIFICACION"
FROM
  propiedad
GROUP BY
  CASE UPPER(NVL(id_tipo_propiedad,'?'))
    WHEN 'A' THEN 'CASA'
    WHEN 'B' THEN 'DEPARTAMENTO'
    WHEN 'C' THEN 'LOCAL'
    WHEN 'D' THEN 'PARCELA SIN CASA'
    WHEN 'E' THEN 'PARCELA CON CASA'
    ELSE 'TIPO N/D'
  END
HAVING
  ROUND(AVG(
      CASE WHEN NVL(superficie,0) > 0
           THEN NVL(valor_arriendo,0) / superficie
           ELSE NULL
      END
  )) > 1000
ORDER BY
  ROUND(AVG(
      CASE WHEN NVL(superficie,0) > 0
           THEN NVL(valor_arriendo,0) / superficie
           ELSE NULL
      END
  )) DESC
;

PROMPT ============================================================
PROMPT ===================  FIN DEL SCRIPT  =======================
PROMPT ============================================================

SET SERVEROUTPUT ON;

/* Creo y asigno la fecha de proceso (bind) */
VAR b_fecha_proceso VARCHAR2(10)
EXEC :b_fecha_proceso := TO_CHAR(SYSDATE, 'YYYY-MM-DD');

DECLARE

/* Declaro variables del mismo tipo de dato y característica
   para asegurar compatibilidad */ 
v_id_emp                            EMPLEADO.id_emp%TYPE;
v_numrun                            EMPLEADO.numrun_emp%TYPE;
v_dv                                EMPLEADO.dvrun_emp%TYPE;
v_appaterno                         EMPLEADO.appaterno_emp%TYPE;
v_apmaterno                         EMPLEADO.apmaterno_emp%TYPE;
v_pnombre                           EMPLEADO.pnombre_emp%TYPE;
v_snombre                           EMPLEADO.snombre_emp%TYPE;
v_fecha_nac                         EMPLEADO.fecha_nac%TYPE;
v_fecha_contrato                    EMPLEADO.fecha_contrato%TYPE;
v_sueldo_base                       EMPLEADO.sueldo_base%TYPE;

v_estado_civil                      ESTADO_CIVIL.nombre_estado_civil%TYPE;

/* Variables auxiliares para cálculos en PL/SQL */

v_total_emps                        NUMBER := 0;
v_iter_ok                           NUMBER := 0;

v_run_str                           VARCHAR2(20);
v_tercer_dig_run                    VARCHAR2(1);

v_anios_trabajados                  NUMBER := 0;
v_largo_pnombre                     NUMBER := 0;

v_usuario                           VARCHAR2(20);
v_clave                             VARCHAR2(20);

v_ap_letters                        VARCHAR2(2);

v_last_digit_sueldo                 NUMBER := 0;
v_last3_minus1                      NUMBER := 0;
v_last3_str                         VARCHAR2(3);

v_anio_nac_mas2                     NUMBER := 0;

v_mes_anio_bd                       VARCHAR2(6);

BEGIN
  EXECUTE IMMEDIATE 'TRUNCATE TABLE USUARIO_CLAVE';

  /* Total de empleados a procesar */
  SELECT COUNT(*)
    INTO v_total_emps
    FROM EMPLEADO
   WHERE id_emp BETWEEN 100 AND 320;
 
  /* Procesar empleados desde 100 hasta 320 */
  v_id_emp := 100;

  WHILE v_id_emp <= 320 LOOP
    /* SQL: Recuperar datos del empleado sin realizar
       ningún tipo de cálculo */
    SELECT e.id_emp,
           e.numrun_emp,
           e.dvrun_emp,
           e.appaterno_emp,
           e.apmaterno_emp,
           e.pnombre_emp,
           e.snombre_emp,
           e.fecha_nac,
           e.fecha_contrato,
           e.sueldo_base,
           ec.nombre_estado_civil
      INTO v_id_emp,
           v_numrun, 
           v_dv,
           v_appaterno,
           v_apmaterno,
           v_pnombre,
           v_snombre,
           v_fecha_nac,
           v_fecha_contrato,
           v_sueldo_base,
           v_estado_civil
      FROM EMPLEADO e
INNER JOIN estado_civil ec
        ON ec.id_estado_civil = e.id_estado_civil
     WHERE e.id_emp = v_id_emp;
     
  /* PL/SQL: Cálculos */
  v_largo_pnombre := LENGTH(TRIM(v_pnombre));
  
  v_anios_trabajados :=
    TRUNC(MONTHS_BETWEEN(TO_DATE(:b_fecha_proceso, 'YYYY-MM-DD'), v_fecha_contrato) / 12);
    
  IF v_anios_trabajados < 0 THEN
     v_anios_trabajados := 0;
  END IF;
  
  v_last_digit_sueldo := MOD(v_sueldo_base, 10);
  
  /* Tercer dígito del RUN (de izquierda a derecha) */
  v_run_str := TO_CHAR(v_numrun);
  v_tercer_dig_run := SUBSTR(v_run_str, 3, 1);
  
  /* Año nacimiento + 2 */
  v_anio_nac_mas2 := TO_NUMBER(TO_CHAR(v_fecha_nac, 'YYYY')) + 2;
  
  /* Últimos 3 dígitos del sueldo - 1 */
  v_last3_minus1 := MOD(v_sueldo_base, 1000) - 1;
  IF v_last3_minus1 < 0 THEN
     v_last3_minus1 := 0;
  END IF;
  v_last3_str := LPAD(TO_CHAR(v_last3_minus1), 3, '0');
  
  /* Mes y año BD: 'MMYYYY' */
  v_mes_anio_bd := TO_CHAR(SYSDATE, 'MMYYYY');
  
  /* 2 letras del apellido paterno según estado civil */
  DECLARE
    l_len NUMBER := LENGTH(TRIM(v_appaterno));
  BEGIN
    IF UPPER(v_estado_civil) IN ('CASADO', 'ACUERDO DE UNION CIVIL') THEN
       v_ap_letters := LOWER(SUBSTR(TRIM(v_appaterno), 1, 2));
       
    ELSIF UPPER(v_estado_civil) IN ('DIVORCIADO', 'SOLTERO') THEN
       v_ap_letters := LOWER(
         SUBSTR(TRIM(v_appaterno), 1, 1) ||
         SUBSTR(TRIM(v_appaterno), l_len, 1)
       );
       
    ELSIF UPPER(v_estado_civil) = 'VIUDO' THEN
      IF l_len >= 3 THEN
        v_ap_letters := LOWER(
          SUBSTR(TRIM(v_appaterno), l_len - 2, 1) ||
          SUBSTR(TRIM(v_appaterno), l_len - 1, 1)
        );
      ELSE
        v_ap_letters := LOWER(SUBSTR(TRIM(v_appaterno), 1, 2));
      END IF;
      
    ELSIF UPPER(v_estado_civil) = 'SEPARADO' THEN
       IF l_len >= 2 THEN
          v_ap_letters := LOWER(SUBSTR(TRIM(v_appaterno), l_len - 1, 2));
       ELSE
          v_ap_letters := LOWER(SUBSTR(TRIM(v_appaterno), 1, 2));
       END IF;

    ELSE
       v_ap_letters := LOWER(SUBSTR(TRIM(v_appaterno), 1, 2));
    END IF;
  END;
    
    /* PL/SQL: Construcción del 'nombre de usuario' */
    v_usuario :=
      LOWER(SUBSTR(TRIM(v_estado_civil), 1, 1)) ||
      UPPER(SUBSTR(TRIM(v_pnombre), 1, 3)) ||
      TO_CHAR(v_largo_pnombre) ||
      '*' ||
      TO_CHAR(v_last_digit_sueldo) ||
      v_dv ||
      TO_CHAR(v_anios_trabajados);
      
    IF v_anios_trabajados < 10 THEN
       v_usuario := v_usuario || 'X';
    END IF;
    
    /* PL/SQL: Construcción de 'la clave' */
    v_clave :=
      v_tercer_dig_run ||
      TO_CHAR(v_anio_nac_mas2) ||
      v_last3_str ||
      v_ap_letters ||
      TO_CHAR(v_id_emp) ||
      v_mes_anio_bd;
      
    /* SQL: Insertar resultado en usuario_clave */
    INSERT INTO USUARIO_CLAVE (id_emp, numrun_emp, dvrun_emp, nombre_empleado, nombre_usuario, clave_usuario)
    VALUES (
      v_id_emp,
      v_numrun,
      v_dv,
      TRIM(v_pnombre || ' ' || NVL(v_snombre, '') || ' ' || v_appaterno || ' ' || v_apmaterno),
      v_usuario,
      v_clave
    );

    v_iter_ok := v_iter_ok + 1;

    -- siguiente empleado (10 en 10)
    v_id_emp := v_id_emp + 10;

  END LOOP;
  
  IF v_iter_ok = v_total_emps THEN
    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Proceso OK. Empleados procesados: ' || v_iter_ok || ' / ' || v_total_emps);
  ELSE
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Proceso INCOMPLETO. Se hizo ROLLBACK. Iteraciones: ' || v_iter_ok || ' / ' || v_total_emps);
  END IF;

EXCEPTION
  WHEN NO_DATA_FOUND THEN
    -- Si por algún motivo falta un id en el rango
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('ERROR: NO_DATA_FOUND. Se hizo ROLLBACK.');

  WHEN OTHERS THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('ERROR: ' || SQLERRM || '. Se hizo ROLLBACK.');
END;
/

SELECT *
  FROM USUARIO_CLAVE
 ORDER BY id_emp;
 
/* Para verificar datos desde la tabla EMPLEADO */
SELECT * FROM EMPLEADO
ORDER BY id_emp;
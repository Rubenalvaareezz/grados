-- =====================================================================
-- Autor: Rubén Álvarez Rubio
-- Descripción: Lab 7 · Transacciones (transactions.sql)
-- Orden: CreateDB → PopulateDB → functions → triggers → transactions.sql
-- =====================================================================

/* =====================================================================
   CÓMO HACER UN PROCEDIMIENTO TRANSACCIONAL (léelo con el enunciado)
   =====================================================================

   ¿QUÉ ES UNA TRANSACCIÓN?
     Un grupo de órdenes que se hacen TODAS o NINGUNA («todo o nada»).
     Lo típico: «crea X y su primer Y; si falla Y, X tampoco debe quedar».
     Ej. de este lab: crear un GRUPO y asignarle su PROFESOR: si falla el
     profesor, el grupo no se queda creado.

   LAS 3 ÓRDENES
     START TRANSACTION;  → empieza: los cambios quedan «pendientes»
     COMMIT;             → todo bien: se GUARDAN
     ROLLBACK;           → algo falló: se DESHACEN todos desde el START
   ⚠️ Solo se pueden deshacer INSERT / UPDATE / DELETE (no CREATE/DROP).

   ---------------------------------------------------------------------
   LA PLANTILLA  (casi todo es copia-pega; solo piensas PARÁMETROS e INSERT)
   ---------------------------------------------------------------------
     DELIMITER //                                    copia-pega
     CREATE OR REPLACE PROCEDURE p_nombre(           el nombre que te den
         IN p_dato1 TIPO,                            un parámetro por cada dato (CON «IN»)
         IN p_ultimo TIPO                            el último SIN coma
     )
     BEGIN                                           copia-pega
         DECLARE v_id INT;                           1º las variables
         DECLARE EXIT HANDLER FOR SQLEXCEPTION       2º el «paracaídas» (copia-pega)
         BEGIN
             ROLLBACK;                               deshace todo lo hecho
             RESIGNAL;                               y enseña el error original
         END;
         START TRANSACTION;                          copia-pega
             INSERT INTO madre (...) VALUES (p_...);          ← piensas
             SET v_id = LAST_INSERT_ID();                     copia-pega (id recién creado)
             INSERT INTO hija (..., madre_id) VALUES (..., v_id);   ← piensas
         COMMIT;                                     copia-pega
     END //
     DELIMITER ;                                     con espacio

   ---------------------------------------------------------------------
   PASO A PASO
   ---------------------------------------------------------------------
   1. PARÁMETROS = los datos que hacen falta para los dos INSERT.
      Si te dan una llamada de prueba (CALL ...), son sus valores EN ORDEN.
      A cada uno: IN + nombre p_ + tipo
        texto → VARCHAR(100) · número → INT · con decimales → DECIMAL(4,1)
        fecha ('2026-07-01') → DATE
      ⚠️ Los nombres de la cabecera tienen que ser EXACTAMENTE los que
         uses abajo (p_places arriba y p_place abajo = error).
   2. PRIMER INSERT (la tabla «madre»): sus columnas y, en VALUES, los p_.
   3. SET v_id = LAST_INSERT_ID();  → el id AUTO_INCREMENT que acaba de
      recibir la fila del primer INSERT (para enlazar la segunda con ella).
   4. SEGUNDO INSERT (la tabla «hija»):
        · en el primer paréntesis, NOMBRES DE COLUMNAS de la tabla
        · en VALUES: v_id (la FK a la madre) + sus p_ + valores fijos
      Valor fijo: si el enunciado dice su valor y no viene como
      parámetro, se escribe directamente (ej. un BOOLEAN que empieza en 0).
      ⚠️ Toda columna NOT NULL tiene que ir en el INSERT
         (si no: «Field 'x' doesn't have a default value»).
   5. COMMIT;
   ⚠️ Dentro del procedimiento NUNCA valores fijos de las pruebas: esos
      van en el CALL. Dentro, los p_.

   VARIANTE «cambia algo y crea otra cosa» (UPDATE/DELETE + INSERT):
     Igual, pero la primera orden es un UPDATE o DELETE. Si hace falta un
     dato de la fila original, primero SELECT ... INTO v_dato.
     Si el INSERT falla, el ROLLBACK deshace TAMBIÉN el UPDATE/DELETE.
     → Ejemplo 4 de este archivo.

   ---------------------------------------------------------------------
   CÓMO PROBARLO
   ---------------------------------------------------------------------
   · La llamada que debe funcionar, activa. La que debe fallar, comentada
     (si no, F9 se para ahí) y debajo el error que sale.
   · Un CALL NO enseña tabla de resultados. Para VER lo que ha hecho,
     un SELECT después.
   · Demostrar el ROLLBACK: ejecuta (Ctrl+F9) la llamada que falla → sale
     el error → haz un SELECT de lo que creaba el primer INSERT → NO está
     (llegó a insertarse, pero el ROLLBACK lo deshizo).

   ---------------------------------------------------------------------
   ANTES DE EJECUTAR, REVISA
   ---------------------------------------------------------------------
   [ ] En el paréntesis de columnas van COLUMNAS, no variables (v_id va en VALUES)
   [ ] Nombres de parámetros iguales arriba y abajo · sin guiones (p-x = resta)
   [ ] Sin coma tras el último parámetro · ) y luego BEGIN (sin ;)
   [ ] Primero DECLARE de variables, después el HANDLER
   [ ] SET con el mismo nombre de variable que el DECLARE
   [ ] DELIMITER ; con espacio
   ===================================================================== */

USE grados;

-- =====================================================================
-- EJEMPLO 1 · Transacción «a mano» (para entender COMMIT y ROLLBACK)
-- Ejecútalo línea a línea en una pestaña de pruebas:
--
--   START TRANSACTION;                                   -- empiezo
--   UPDATE grades SET grade_value = 10 WHERE grade_id = 3;   -- cambio una nota
--   SELECT grade_value FROM grades WHERE grade_id = 3;   -- ves 10.00
--   ROLLBACK;                                            -- deshago
--   SELECT grade_value FROM grades WHERE grade_id = 3;   -- vuelve a 5.40
--
-- Si en vez de ROLLBACK pones COMMIT, el 10 se queda guardado.
-- =====================================================================

-- =====================================================================
-- EJEMPLO 2 · p_create_group_with_professor  (la plantilla típica)
-- Qué hace: crea un GRUPO (madre) y le asigna su PROFESOR (hija) en una
--   transacción: o se guardan las dos cosas, o ninguna.
-- Uso (bien):
--   CALL p_create_group_with_professor(12, 'T1', 'Teoría', 2024, 4, 6.0);
--   SELECT * FROM `groups` WHERE subject_id = 12;         -- sale el grupo
-- Uso (falla): el profesor 9999 no existe → error de FK en el 2º INSERT →
--   ROLLBACK → el grupo de 2025 tampoco se queda:
--   CALL p_create_group_with_professor(12, 'T1', 'Teoría', 2025, 9999, 6.0);
--   SELECT * FROM `groups` WHERE subject_id = 12 AND academic_year = 2025;  -- vacío
-- =====================================================================
DELIMITER //                                          -- dentro hay ; → el fin pasa a ser //
CREATE OR REPLACE PROCEDURE p_create_group_with_professor(   -- nombre del procedimiento
    IN p_subject_id INT,                              -- datos del GRUPO (primer INSERT)...
    IN p_group_name VARCHAR(40),
    IN p_activity VARCHAR(15),
    IN p_academic_year INT,
    IN p_professor_id INT,                            -- ...datos de la CARGA DOCENTE (segundo INSERT)
    IN p_credits DECIMAL(4,1)                         -- el último SIN coma
)                                                     -- cierra los parámetros (sin ;)
BEGIN
    DECLARE v_group_id INT;                           -- 1º variables: aquí guardo el id del grupo nuevo

    DECLARE EXIT HANDLER FOR SQLEXCEPTION             -- 2º paracaídas: si CUALQUIER orden falla...
    BEGIN
        ROLLBACK;                                     -- ...deshago lo que llevara hecho
        RESIGNAL;                                     -- ...y enseño el error original
    END;

    START TRANSACTION;                                -- empieza el «todo o nada»

        INSERT INTO `groups` (subject_id, group_name, activity, academic_year)   -- 1) la MADRE: columnas de la tabla
        VALUES (p_subject_id, p_group_name, p_activity, p_academic_year);       --    valores = los parámetros, en el mismo orden

        SET v_group_id = LAST_INSERT_ID();            -- id AUTO_INCREMENT que acaba de recibir el grupo

        INSERT INTO teaching_loads (professor_id, group_id, credits)            -- 2) la HIJA: columnas de la tabla
        VALUES (p_professor_id, v_group_id, p_credits);                         --    v_group_id = el grupo recién creado

    COMMIT;                                           -- las dos bien → se guardan
END //
DELIMITER ;                                           -- volvemos a ; (con espacio)

-- =====================================================================
-- EJEMPLO 3 · p_enroll_student_with_group  (dos INSERT sin LAST_INSERT_ID)
-- Qué hace: matricula a un alumno en una asignatura Y lo mete en uno de
--   sus grupos. Aquí no hace falta LAST_INSERT_ID porque la segunda fila
--   no apunta a la primera: los dos ids vienen como parámetros.
-- Uso (bien):  CALL p_enroll_student_with_group(21, 1, 4);
--              -- alumno 21 en FP (asig. 1) y en su T1 2024 (grupo 4)
-- Uso (falla): CALL p_enroll_student_with_group(22, 12, 4);
--              -- se matricula en MD (12), pero el grupo 4 es de FP →
--              -- RN07 (no matriculado en FP) → ROLLBACK:
--              -- la matrícula del 22 en MD tampoco se queda.
-- =====================================================================
DELIMITER //
CREATE OR REPLACE PROCEDURE p_enroll_student_with_group(
    IN p_student_id INT,                              -- el alumno
    IN p_subject_id INT,                              -- la asignatura en la que se matricula
    IN p_group_id INT                                 -- el grupo en el que entra (último, sin coma)
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION             -- paracaídas (aquí no hay variables que declarar antes)
    BEGIN
        ROLLBACK;                                     -- deshago
        RESIGNAL;                                     -- y enseño el error
    END;

    START TRANSACTION;
        INSERT INTO students_subjects (student_id, subject_id)   -- 1) la matrícula
        VALUES (p_student_id, p_subject_id);

        INSERT INTO students_groups (student_id, group_id)       -- 2) el grupo
        VALUES (p_student_id, p_group_id);                       --    (aquí saltan los triggers RN04/RN07)
    COMMIT;                                           -- todo bien → se guarda
END //
DELIMITER ;

-- =====================================================================
-- EJEMPLO 4 · p_move_student_group  (variante: DELETE + INSERT)
-- Qué hace: cambia a un alumno de grupo: lo SACA del grupo viejo y lo
--   METE en el nuevo, en una transacción. Si no puede entrar en el nuevo
--   (lo impide un trigger), el ROLLBACK deshace también la salida del
--   viejo: el alumno se queda donde estaba.
-- (Con un UPDATE en vez del DELETE sería igual.)
-- Uso (bien):  CALL p_move_student_group(6, 2, 3);
--              -- el 6 pasa del L1 (grupo 2) al L2 (grupo 3) de IISSI-1
-- Uso (falla): CALL p_move_student_group(7, 2, 1);
--              -- el 7 ya está en la teoría (grupo 1) → RN04 → ROLLBACK:
--              SELECT * FROM students_groups WHERE student_id = 7;   -- sigue en el grupo 2
-- =====================================================================
DELIMITER //
CREATE OR REPLACE PROCEDURE p_move_student_group(
    IN p_student_id INT,                              -- el alumno
    IN p_old_group_id INT,                            -- grupo del que sale
    IN p_new_group_id INT                             -- grupo al que entra (último, sin coma)
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION             -- paracaídas
    BEGIN
        ROLLBACK;                                     -- deshace también el DELETE
        RESIGNAL;                                     -- y enseña el error del trigger
    END;

    START TRANSACTION;
        DELETE FROM students_groups                   -- 1) lo saco del grupo viejo
        WHERE student_id = p_student_id
          AND group_id = p_old_group_id;

        INSERT INTO students_groups (student_id, group_id)   -- 2) lo meto en el nuevo
        VALUES (p_student_id, p_new_group_id);               --    (aquí saltan RN04/RN07)
    COMMIT;
END //
DELIMITER ;

-- =====================================================================
-- (Teoría) NIVELES DE AISLAMIENTO — solo para saber que existen:
--   SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;  -- ve cambios sin COMMIT de otros
--   SET TRANSACTION ISOLATION LEVEL READ COMMITTED;    -- solo ve cambios confirmados
--   SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;   -- (por defecto en MariaDB)
--   SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;      -- el más estricto
-- Se escribe ANTES del START TRANSACTION.
-- =====================================================================

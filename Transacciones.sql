USE grados;

-- =====================================================================
-- EJEMPLO 1 · Transacción «a mano» (para entender COMMIT y ROLLBACK)
-- Ejecútalo línea a línea en una pestaña de pruebas:
--
--   START TRANSACTION;
--   UPDATE grades SET grade_value = 10 WHERE grade_id = 3;
--   SELECT grade_value FROM grades WHERE grade_id = 3;   -- ves 10.00
--   ROLLBACK;                                            -- deshago
--   SELECT grade_value FROM grades WHERE grade_id = 3;   -- vuelve a 5.40
--
-- Si en vez de ROLLBACK pones COMMIT, el 10 se queda guardado.
-- =====================================================================

-- =====================================================================
-- EJEMPLO 2 · p_create_group_with_professor
-- Qué hace: crea un GRUPO y le asigna su PROFESOR, en una transacción:
--   o se guardan las dos cosas, o ninguna.
-- ¿Por qué? Un grupo sin profesor no tiene sentido. Si falla la
--   asignación del profesor, el grupo tampoco debe quedarse creado.
-- Uso (bien):
--   CALL p_create_group_with_professor(12, 'T1', 'Teoría', 2024, 4, 6.0);
--   SELECT * FROM `groups` WHERE subject_id = 12;         -- sale el grupo
-- Uso (falla): profesor 9999 no existe → error de FK en el 2º INSERT →
--   ROLLBACK → el grupo T1 de MD de 2025 NO se queda:
--   CALL p_create_group_with_professor(12, 'T1', 'Teoría', 2025, 9999, 6.0);
--   SELECT * FROM `groups` WHERE subject_id = 12 AND academic_year = 2025;  -- vacío
-- =====================================================================
DELIMITER //
CREATE OR REPLACE PROCEDURE p_create_group_with_professor(
    IN p_subject_id INT,
    IN p_group_name VARCHAR(40),
    IN p_activity VARCHAR(15),
    IN p_academic_year INT,
    IN p_professor_id INT,
    IN p_credits DECIMAL(4,1)
)
BEGIN
    DECLARE v_group_id INT;                           -- id del grupo nuevo

    DECLARE EXIT HANDLER FOR SQLEXCEPTION             -- si CUALQUIER orden falla…
    BEGIN
        ROLLBACK;                                     -- …deshago lo que llevara hecho
        RESIGNAL;                                     -- …y enseño el error original
    END;

    START TRANSACTION;                                -- empieza el «todo o nada»

        INSERT INTO `groups` (subject_id, group_name, activity, academic_year)   -- 1) el grupo
        VALUES (p_subject_id, p_group_name, p_activity, p_academic_year);

        SET v_group_id = LAST_INSERT_ID();            -- id que acaba de recibir el grupo

        INSERT INTO teaching_loads (professor_id, group_id, credits)            -- 2) su profesor
        VALUES (p_professor_id, v_group_id, p_credits);

    COMMIT;                                           -- las dos bien → se guardan
END //
DELIMITER ;

-- =====================================================================
-- EJEMPLO 3 · p_enroll_student_with_group
-- Qué hace: matricula a un alumno en una asignatura Y lo mete en uno de
--   sus grupos, en una transacción.
-- ¿Por qué? Si falla meterlo en el grupo (por ejemplo, por la RN04),
--   la matrícula tampoco debe quedarse a medias.
-- Uso (bien):  CALL p_enroll_student_with_group(21, 1, 4);
--              -- alumno 21 en FP (asig. 1) y en su T1 2024 (grupo 4)
-- Uso (falla): CALL p_enroll_student_with_group(22, 12, 4);
--              -- se matricula en MD (12), pero el grupo 4 es de FP →
--              -- RN07 (no matriculado en FP) → ROLLBACK:
--              -- la matrícula del 22 en MD tampoco se queda.
-- =====================================================================
DELIMITER //
CREATE OR REPLACE PROCEDURE p_enroll_student_with_group(
    IN p_student_id INT,
    IN p_subject_id INT,
    IN p_group_id INT
)
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    START TRANSACTION;
        INSERT INTO students_subjects (student_id, subject_id)   -- 1) la matrícula
        VALUES (p_student_id, p_subject_id);

        INSERT INTO students_groups (student_id, group_id)       -- 2) el grupo
        VALUES (p_student_id, p_group_id);                       --    (aquí saltan RN04/RN07)
    COMMIT;
END //
DELIMITER ;

-- =====================================================================
-- (Teoría, Tema 12) NIVELES DE AISLAMIENTO — solo para saber que existen:
--   SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;  -- ve cambios sin COMMIT de otros
--   SET TRANSACTION ISOLATION LEVEL READ COMMITTED;    -- solo ve cambios confirmados
--   SET TRANSACTION ISOLATION LEVEL REPEATABLE READ;   -- (por defecto en MariaDB)
--   SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;      -- el más estricto
-- Se escribe ANTES del START TRANSACTION.
-- =====================================================================

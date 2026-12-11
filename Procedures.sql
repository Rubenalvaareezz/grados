USE grados;

DELIMITER //

-- =====================================================================
-- PROCEDIMIENTO 1 · p_delete_student_grades  (RF02 del Lab 0)
-- Qué hace: borra TODAS las notas de un alumno, dado su DNI.
-- Cómo funciona (2 pasos):
--   1) Las notas no guardan el DNI sino el student_id, así que busco el
--      id con un JOIN people-students y lo GUARDO con SELECT ... INTO.
--   2) Borro de grades las filas de ese student_id.
-- Uso:  CALL p_delete_student_grades('10000006F');
-- =====================================================================
CREATE OR REPLACE PROCEDURE p_delete_student_grades(
    IN p_student_dni CHAR(9)                          -- ENTRADA: DNI del alumno
)
BEGIN
    DECLARE v_student_id INT;                         -- cajita para el id del alumno

    SELECT s.student_id INTO v_student_id             -- busco el id y lo guardo
    FROM people p
    JOIN students s ON p.person_id = s.student_id     -- el alumno ES la persona (mismo id)
    WHERE p.dni = p_student_dni;                      -- la persona con el DNI que me pasan

    DELETE FROM grades WHERE student_id = v_student_id;   -- borro sus notas
END //

-- =====================================================================
-- PROCEDIMIENTO 2 · p_delete_all_data
-- Qué hace: vacía TODAS las tablas (las tablas siguen existiendo).
-- Cómo funciona: un DELETE por tabla, EN ORDEN DE HIJAS A PADRES.
--   Las FOREIGN KEY no dejan borrar un padre que todavía tiene hijos
--   apuntándole → se borra al revés que los INSERT.
--   (En p_populate el orden da igual porque se apaga la vigilancia con
--    SET FOREIGN_KEY_CHECKS = 0.)
-- Uso:  CALL p_delete_all_data();   CALL p_populate();  -- para recuperar
-- =====================================================================
CREATE OR REPLACE PROCEDURE p_delete_all_data()
BEGIN
    DELETE FROM grades;              -- 1º las tablas a las que NO apunta nadie
    DELETE FROM teaching_loads;
    DELETE FROM students_groups;
    DELETE FROM students_subjects;
    DELETE FROM `groups`;            -- 2º grupos (ya no los apunta nadie)
    DELETE FROM subjects;            -- 3º asignaturas (las apuntaba groups)
    DELETE FROM students;            -- 4º alumnos y profesores
    DELETE FROM professors;
    DELETE FROM degrees;             -- 5º grados (los apuntaba subjects)
    DELETE FROM people;              -- 6º personas: la última
END //

-- =====================================================================
-- PROCEDIMIENTO 3 · p_student_average   (ejemplo de parámetro OUT)
-- Qué hace: calcula la nota media de un alumno y la DEVUELVE.
-- Clave: el parámetro OUT devuelve un valor; fuera se recoge con @.
-- Uso:  CALL p_student_average(6, @media);
--       SELECT @media;
-- Si el alumno no tiene notas, AVG devuelve NULL.
-- =====================================================================
CREATE OR REPLACE PROCEDURE p_student_average(
    IN p_student_id INT,                              -- ENTRADA: id del alumno
    OUT p_average DECIMAL(4,2)                        -- SALIDA: su media
)
BEGIN
    SELECT AVG(grade_value) INTO p_average            -- calcula y lo deja en el OUT
    FROM grades
    WHERE student_id = p_student_id;                  -- solo las notas de ese alumno
END //

-- =====================================================================
-- PROCEDIMIENTO 4 · p_boost_group_grades
-- Qué hace: sube un 15 % las notas entre 4.5 y 8 de un grupo en una
--           convocatoria (nunca por encima de 10) y dice cuántas cambió.
-- Claves:
--   grade_value * 1.15  → +15 %
--   LEAST(x, 10.0)      → el MENOR de los dos: hace de tope en 10
--   ROW_COUNT()         → nº de filas que cambió la orden ANTERIOR
--                         (úsalo justo después del UPDATE)
--   SELECT sin FROM     → muestra variables como si fuera una tabla
-- Uso:  CALL p_boost_group_grades(1, 'Primera');   → T1 · 11
-- =====================================================================
CREATE OR REPLACE PROCEDURE p_boost_group_grades(
    IN p_group_id INT,                                -- ENTRADA: id del grupo
    IN p_exam_call VARCHAR(20)                        -- ENTRADA: convocatoria
)
BEGIN
    DECLARE v_affected_rows INT;                      -- nº de notas cambiadas
    DECLARE v_group_name VARCHAR(40);                 -- nombre del grupo (T1, L1...)

    SELECT group_name INTO v_group_name               -- paso 1: guardo el nombre
    FROM `groups`
    WHERE group_id = p_group_id;

    UPDATE grades                                     -- paso 2: subo las notas
    SET grade_value = LEAST(grade_value * 1.15, 10.0)
    WHERE group_id = p_group_id                       -- de ese grupo
      AND exam_call = p_exam_call                     -- de esa convocatoria
      AND grade_value BETWEEN 4.5 AND 8.0;            -- solo entre 4.5 y 8

    SET v_affected_rows = ROW_COUNT();                -- paso 3: cuántas cambió

    SELECT v_group_name AS group_name,                -- paso 4: lo muestro
           v_affected_rows AS updated_grades;
END //

-- =====================================================================
-- PROCEDIMIENTO 5 · p_assign_honors
-- Qué hace: da las MH de un grupo en una convocatoria a las MEJORES
--           notas >= 9, como mucho al 5 % de los alumnos del grupo.
-- Claves:
--   FLOOR(x)          → redondea hacia abajo (19 alumnos → 0,95 → 0)
--   IF ... ELSE ...   → si el 5 % es 0, aviso; si no, reparto
--   CONCAT(...)       → junta textos para el mensaje
--   Tabla derivada    → MariaDB NO deja LIMIT dentro de IN (...), así que
--                       la consulta con LIMIT se mete DENTRO de otra y se
--                       le da nombre con AS (aquí: selected_grades).
-- Uso:  CALL p_assign_honors(1, 'Primera');   → solo el 9.8 se queda con MH
--       CALL p_assign_honors(2, 'Primera');   → mensaje: el 5 % de 10 es 0
-- =====================================================================
CREATE OR REPLACE PROCEDURE p_assign_honors(
    IN p_group_id INT,
    IN p_exam_call VARCHAR(20)
)
BEGIN
    DECLARE v_total_students INT;                     -- alumnos del grupo
    DECLARE v_max_honors INT;                         -- máximo de MH (5 %)

    SELECT COUNT(*) INTO v_total_students             -- paso 1: cuento alumnos
    FROM students_groups
    WHERE group_id = p_group_id;

    SET v_max_honors = FLOOR(v_total_students * 0.05); -- paso 2: el 5 %, hacia abajo

    IF v_max_honors = 0 THEN                          -- paso 3: ¿se puede dar alguna?
        SELECT CONCAT('No se pueden asignar matrículas de honor: ',
                      'el 5% de ', v_total_students,
                      ' estudiantes matriculados es 0') AS mensaje;
    ELSE
        UPDATE grades                                 -- 3a: quito todas las MH
        SET with_honors = 0                           --     (empiezo de cero)
        WHERE group_id = p_group_id
          AND exam_call = p_exam_call;

        UPDATE grades                                 -- 3b: MH a las N mejores >= 9
        SET with_honors = 1
        WHERE grade_id IN (
            SELECT selected_grades.grade_id
            FROM (
                SELECT grade_id
                FROM grades
                WHERE group_id = p_group_id
                  AND exam_call = p_exam_call
                  AND grade_value >= 9.0
                ORDER BY grade_value DESC
                LIMIT v_max_honors
            ) AS selected_grades                      -- tabla derivada (nombre obligatorio)
        );
    END IF;
END //

DELIMITER ;
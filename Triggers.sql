USE grados;

DELIMITER //

-- =====================================================================
-- RN02 · Un alumno solo puede tener notas en grupos a los que pertenece.
-- Tabla vigilada: grades (alguien mete una nota).
-- Comprobación: ¿existe (alumno, grupo) en students_groups?
--   Uso la función f_is_student_in_group (functions.sql).
-- Prueba que debe FALLAR:
--   INSERT INTO grades (student_id, group_id, grade_value, exam_call)
--   VALUES (6, 3, 7.0, 'Primera');   -- el 6 no está en el grupo 3 (L2)
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_grades_rn02
BEFORE INSERT ON grades
FOR EACH ROW
BEGIN
    IF NOT f_is_student_in_group(NEW.student_id, NEW.group_id) THEN   -- si NO está en el grupo…
        SIGNAL SQLSTATE '45000'                                        -- …error
            SET MESSAGE_TEXT = 'RN02: El alumno no pertenece a ese grupo';
    END IF;
END //

-- =====================================================================
-- RN17 · Un alumno no puede tener más de una nota para la misma
--        asignatura, convocatoria y año académico.
-- Tabla vigilada: grades.
-- Problema: la nota guarda el GRUPO, no la asignatura ni el año → los
--   saco del grupo (paso 1) y cuento las notas que ya tiene (paso 2).
-- Prueba que debe FALLAR:
--   INSERT INTO grades (student_id, group_id, grade_value, exam_call)
--   VALUES (6, 1, 7.0, 'Primera');   -- el 6 ya tiene Primera en IISSI-1 2024
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_grades_rn17
BEFORE INSERT ON grades
FOR EACH ROW
BEGIN
    DECLARE v_subject_id INT;                         -- asignatura del grupo
    DECLARE v_year INT;                               -- año del grupo
    DECLARE v_count INT;                              -- notas que ya tiene

    -- Paso 1: ¿de qué asignatura y año es el grupo de la nota nueva?
    SELECT subject_id, academic_year INTO v_subject_id, v_year
    FROM `groups`
    WHERE group_id = NEW.group_id;

    -- Paso 2: ¿cuántas notas tiene ya ese alumno en esa asignatura,
    --         convocatoria y año (en cualquier grupo)?
    SELECT COUNT(*) INTO v_count
    FROM grades g
    JOIN `groups` gr ON g.group_id = gr.group_id
    WHERE g.student_id = NEW.student_id
      AND gr.subject_id = v_subject_id
      AND gr.academic_year = v_year
      AND g.exam_call = NEW.exam_call;

    IF v_count > 0 THEN                               -- ya tenía una → error
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'RN17: El alumno ya tiene nota en esa asignatura, convocatoria y año';
    END IF;
END //

-- =====================================================================
-- RN05 · Una nota no puede cambiar de una vez más de 4 puntos.
-- Tabla vigilada: grades, al MODIFICAR (BEFORE UPDATE).
-- Clave: OLD = valor de antes, NEW = valor nuevo. ABS = valor absoluto
--   (la diferencia sin signo: vale para subir y para bajar).
-- Prueba que debe FALLAR:
--   UPDATE grades SET grade_value = 9.5 WHERE grade_id = 3;   -- 5.4 → 9.5 (+4.1)
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bu_grades_rn05
BEFORE UPDATE ON grades
FOR EACH ROW
BEGIN
    IF ABS(NEW.grade_value - OLD.grade_value) > 4 THEN   -- diferencia mayor que 4
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'RN05: Una nota no puede cambiar más de 4 puntos de golpe';
    END IF;
END //

-- =====================================================================
-- RN03 · Un grupo no puede tener más de 2 profesores.
-- Tabla vigilada: teaching_loads (alguien asigna un profesor a un grupo).
-- Comprobación: si el grupo YA tiene 2, no cabe otro.
--   Uso la función f_count_group_professors (functions.sql).
-- Prueba que debe FALLAR:
--   INSERT INTO teaching_loads (professor_id, group_id, credits)
--   VALUES (3, 1, 1.0);   -- el grupo 1 ya tiene a los profesores 1 y 2
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_teaching_loads_rn03
BEFORE INSERT ON teaching_loads
FOR EACH ROW
BEGIN
    IF f_count_group_professors(NEW.group_id) >= 2 THEN   -- ya tiene 2 (o más)
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'RN03: Un grupo no puede tener más de 2 profesores';
    END IF;
END //

-- =====================================================================
-- RN06 · De cada asignatura no puede haber más de 1 grupo de teoría ni
--        más de 2 de laboratorio (en un mismo año académico).
-- Tabla vigilada: groups.
-- Comprobación: cuento los grupos que ya hay de esa asignatura, año y
--   actividad; el límite depende de la actividad (1 teoría, 2 lab).
-- Prueba que debe FALLAR:
--   INSERT INTO `groups` (subject_id, group_name, activity, academic_year)
--   VALUES (11, 'T2', 'Teoría', 2024);   -- IISSI-1 ya tiene T1 en 2024
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_groups_rn06
BEFORE INSERT ON `groups`
FOR EACH ROW
BEGIN
    DECLARE v_count INT;

    SELECT COUNT(*) INTO v_count                      -- grupos que ya existen…
    FROM `groups`
    WHERE subject_id = NEW.subject_id                 -- …de esa asignatura
      AND academic_year = NEW.academic_year           -- …de ese año
      AND activity = NEW.activity;                    -- …de esa actividad

    IF (NEW.activity = 'Teoría' AND v_count >= 1)        -- ya hay 1 de teoría
       OR (NEW.activity = 'Laboratorio' AND v_count >= 2) THEN   -- o ya hay 2 de lab
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'RN06: Máximo 1 grupo de teoría y 2 de laboratorio por asignatura y año';
    END IF;
END //

-- =====================================================================
-- RN07 · Un alumno solo puede pertenecer a grupos de asignaturas en las
--        que está matriculado.
-- Tabla vigilada: students_groups (alguien mete a un alumno en un grupo).
-- Paso 1: ¿de qué asignatura es el grupo?
-- Paso 2: ¿está matriculado? → función f_is_student_enrolled.
-- ⚠️ Por esta regla, en PopulateDB.sql las matrículas (students_subjects)
--    tienen que insertarse ANTES que students_groups.
-- Prueba que debe FALLAR (necesita un grupo de otra asignatura):
--   INSERT INTO `groups` (group_id, subject_id, group_name, activity, academic_year)
--   VALUES (50, 12, 'T1', 'Teoría', 2024);           -- grupo de MD
--   INSERT INTO students_groups (student_id, group_id) VALUES (6, 50);
--                                                    -- el 6 no está matriculado en MD
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_students_groups_rn07
BEFORE INSERT ON students_groups
FOR EACH ROW
BEGIN
    DECLARE v_subject_id INT;

    SELECT subject_id INTO v_subject_id               -- paso 1: asignatura del grupo
    FROM `groups`
    WHERE group_id = NEW.group_id;

    IF NOT f_is_student_enrolled(NEW.student_id, v_subject_id) THEN   -- paso 2
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'RN07: El alumno no está matriculado en la asignatura del grupo';
    END IF;
END //

-- =====================================================================
-- RN04 · Un alumno no puede estar en más de un grupo de teoría ni en más
--        de un grupo de laboratorio de cada asignatura (en un mismo año).
-- Tabla vigilada: students_groups.
-- Paso 1: datos del grupo nuevo (asignatura, actividad, año).
-- Paso 2: ¿en cuántos grupos de esa asignatura, actividad y año está ya?
-- Prueba que debe FALLAR:
--   INSERT INTO students_groups (student_id, group_id) VALUES (6, 3);
--                     -- el 6 ya está en L1 (grupo 2); el 3 es L2 de IISSI-1
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_students_groups_rn04
BEFORE INSERT ON students_groups
FOR EACH ROW
BEGIN
    DECLARE v_subject_id INT;
    DECLARE v_activity VARCHAR(15);
    DECLARE v_year INT;
    DECLARE v_count INT;

    SELECT subject_id, activity, academic_year        -- paso 1
      INTO v_subject_id, v_activity, v_year
    FROM `groups`
    WHERE group_id = NEW.group_id;

    SELECT COUNT(*) INTO v_count                      -- paso 2
    FROM students_groups sg
    JOIN `groups` gr ON sg.group_id = gr.group_id
    WHERE sg.student_id = NEW.student_id
      AND gr.subject_id = v_subject_id
      AND gr.activity = v_activity
      AND gr.academic_year = v_year;

    IF v_count >= 1 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'RN04: El alumno ya está en un grupo de ese tipo de esa asignatura';
    END IF;
END //

-- =====================================================================
-- RN08 · Un alumno no puede acceder por Selectividad con menos de 16 años.
-- Tabla vigilada: students. La EDAD está en OTRA tabla (people) → trigger.
-- ℹ️ En la práctica la RN12 (edad entre 16 y 70) ya impide edades < 16,
--    así que este trigger es una segunda protección. Sirve de modelo de
--    «trigger que mira un dato de otra tabla».
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_students_rn08
BEFORE INSERT ON students
FOR EACH ROW
BEGIN
    DECLARE v_age INT;

    SELECT age INTO v_age                             -- la edad está en people
    FROM people
    WHERE person_id = NEW.student_id;                 -- el alumno ES la persona

    IF NEW.access_method = 'Selectividad' AND v_age < 16 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'RN08: No se puede acceder por Selectividad con menos de 16 años';
    END IF;
END //

DELIMITER ;
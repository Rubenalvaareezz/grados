-- =====================================================================
-- Autor: Rubén Álvarez Rubio
-- Descripción: Lab 5 · Triggers (disparadores) que implementan las reglas
--              de negocio que NO se pueden hacer con CHECK:
--              RN02, RN17, RN05, RN03, RN06, RN07, RN04 y RN08.
-- Orden: CreateDB.sql → PopulateDB.sql → functions.sql → triggers.sql
-- =====================================================================

/* =====================================================================
   CÓMO HACER UN TRIGGER (léelo con la regla delante)
   =====================================================================

   ¿QUÉ ES?
     Un «portero» que se ejecuta SOLO cada vez que alguien hace un INSERT
     (o UPDATE) en una tabla. Comprueba una regla y, si se incumple,
     lanza un error y la fila NO entra.

   ¿CUÁNDO HACE FALTA UN TRIGGER Y NO UN CHECK?
     Un CHECK solo ve LA FILA nueva. Hace falta trigger si la regla
     necesita mirar:
       · OTRAS FILAS de la tabla   → «máximo 2 profesores por grupo» (RN03)
       · OTRA TABLA                → «solo si está matriculado» (RN07)
       · EL VALOR DE ANTES         → «la nota no puede cambiar más de 4» (RN05)

   ---------------------------------------------------------------------
   EL MÉTODO: 4 PREGUNTAS (A → B → C → D)
   ---------------------------------------------------------------------
   A · ¿QUÉ ESTÁ PROHIBIDO?
       Reescribe la regla como «NO SE PUEDE ... SI ...».
       Lo que va detrás del SI es la condición del IF.
       Ej. RN03: «no se puede asignar un profesor a un grupo SI el grupo
                 ya tiene 2 profesores».

   B · ¿EN QUÉ TABLA ENTRA LA FILA? ¿SE CREA O SE CAMBIA?
       crear, asignar, apuntar, meter   → BEFORE INSERT ON esa_tabla
       cambiar, modificar, subir        → BEFORE UPDATE ON esa_tabla
       Ej. RN03: asignar profesor = INSERT en teaching_loads.

   C · ¿QUÉ DATOS NECESITO? ¿VIENEN EN NEW?
       NEW = la fila que intenta entrar. Todas las columnas que van en el
       INSERT se leen con NEW.columna y NO hay que buscarlas.
       Lo que NO viene en el INSERT hay que ir a buscarlo:
           DECLARE v_dato TIPO                      (una «cajita»)
           SELECT columna INTO v_dato FROM otra_tabla WHERE id = NEW.id
       Ej. RN07: el alumno y el grupo vienen en NEW, pero la ASIGNATURA
                 del grupo no → SELECT subject_id INTO v_subject_id
                 FROM groups WHERE group_id = NEW.group_id
       ⚠️ Para CONTAR lo que ya hay, cuenta en la tabla donde se guarda
          cada «apuntado» (teaching_loads, students_groups...).

   D · UN IF POR CADA PROHIBICIÓN
           IF (lo prohibido) THEN
               SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'RNxx: ...'
           END IF

   ---------------------------------------------------------------------
   TIPOS DE TRIGGER (todos están en este archivo)
   ---------------------------------------------------------------------
   1. CONTAR      «no más de N» → COUNT(*) INTO v_n ...   IF v_n >= N
                   (es >= porque la fila nueva aún no está contada)
                   → RN03, RN06, RN04, RN17
   2. ¿EXISTE?    «solo si está matriculado / pertenece» →
                   IF NOT f_funcion(...)   o   IF NOT EXISTS (SELECT 1 ...)
                   → RN02, RN07
   3. DATO DE OTRA TABLA   → SELECT ... INTO v_x ... IF v_x ...   → RN08
   4. ANTES Y DESPUÉS      → BEFORE UPDATE · NEW.x y OLD.x        → RN05
   Otras condiciones que pueden aparecer:
     «la fecha no puede ser posterior a X»   → IF NEW.fecha > v_x
     «el año de una fecha»                   → YEAR(NEW.fecha)
     «solo si no tiene fecha (está vacía)»   → IF NEW.fecha IS NULL THEN ... END IF
                                               (IS NULL, nunca = NULL)
     «dos datos que deben coincidir»         → IF v_a <> v_b
     «sumar cantidades»                      → COALESCE(SUM(col), 0) INTO v_x
   Comparaciones: «no puede ser anterior a» → prohibido <
                  «no puede ser posterior a» → prohibido >
                  «más de N» → >   «al menos N» → >=   «como máximo N» → <=

   ---------------------------------------------------------------------
   PIEZAS FIJAS (copia-pega)
   ---------------------------------------------------------------------
     DELIMITER //                          dentro hay ; → el fin pasa a ser //
     CREATE OR REPLACE TRIGGER nombre      el nombre que te den
     BEFORE INSERT ON tabla                cuándo y dónde
     FOR EACH ROW                          una vez por cada fila
     BEGIN
         DECLARE ...                       SIEMPRE arriba, con TIPO y ;
         SELECT ... INTO ...;
         IF ... THEN SIGNAL ...; END IF;
     END //
     DELIMITER ;                           con ESPACIO

   ---------------------------------------------------------------------
   CÓMO PROBARLO
   ---------------------------------------------------------------------
   · Cada prueba que debe fallar, comentada y debajo el error que sale.
     Para probarla: quita el --, selecciónala y Ctrl+F9.
   · Las pruebas en orden y de una en una (cada una cambia lo que cuentan
     las siguientes).
   · Prueba los CHECK/UNIQUE de las tablas antes de crear el trigger: si
     el trigger ya existe, salta él primero con otro mensaje.

   ---------------------------------------------------------------------
   ANTES DE EJECUTAR, REVISA
   ---------------------------------------------------------------------
   [ ] DELIMITER // arriba   ·   END //   ·   DELIMITER ;  (con espacio)
   [ ] Cada DECLARE con TIPO y ;   (INT, DATE, DECIMAL(4,2), VARCHAR(15))
   [ ] Cada SELECT ... INTO termina en ;
   [ ] Cada IF con su THEN y su END IF;  (tantos IF como END IF)
   [ ] Un alias (g, gr...) solo vale dentro de SU SELECT
   [ ] Nombres de columnas exactos → Ctrl+Espacio en HeidiSQL
   ===================================================================== */

USE grados;

DELIMITER //                                          -- a partir de aquí las órdenes acaban en //

-- =====================================================================
-- RN02 · Un alumno solo puede tener notas en grupos a los que pertenece.
-- A: no se puede poner una nota SI el alumno no está en ese grupo.
-- B: poner nota = INSERT en grades.
-- C: alumno y grupo vienen en NEW; «¿está en el grupo?» lo dice la
--    función f_is_student_in_group (functions.sql).  → tipo ¿EXISTE?
-- Prueba que debe FALLAR:
--   INSERT INTO grades (student_id, group_id, grade_value, exam_call)
--   VALUES (6, 3, 7.0, 'Primera');   -- el 6 no está en el grupo 3 (L2)
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_grades_rn02            -- nombre: t_ + bi (before insert) + tabla + regla
BEFORE INSERT ON grades                               -- B: antes de meter una fila en grades
FOR EACH ROW                                          -- se ejecuta por cada nota que entra
BEGIN                                                 -- empieza lo que comprueba
    IF NOT f_is_student_in_group(NEW.student_id, NEW.group_id) THEN   -- D: si NO pertenece al grupo...
        SIGNAL SQLSTATE '45000'                                        -- ...lanzo un error (cancela el INSERT)
            SET MESSAGE_TEXT = 'RN02: El alumno no pertenece a ese grupo';  -- mensaje que se verá
    END IF;                                           -- cierro el IF
END //                                                -- fin del trigger

-- =====================================================================
-- RN17 · Un alumno no puede tener más de una nota para la misma
--        asignatura, convocatoria y año académico.
-- A: no se puede poner nota SI ya tiene una de esa asignatura, convocatoria y año.
-- B: INSERT en grades.
-- C: la nota guarda el GRUPO, no la asignatura ni el año → los busco en
--    groups (paso 1) y luego cuento las notas que ya tiene (paso 2).
--    → tipo DATO DE OTRA TABLA + CONTAR
-- Prueba que debe FALLAR:
--   INSERT INTO grades (student_id, group_id, grade_value, exam_call)
--   VALUES (6, 1, 7.0, 'Primera');   -- el 6 ya tiene Primera en IISSI-1 2024
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_grades_rn17            -- nombre del trigger
BEFORE INSERT ON grades                               -- B: al meter una nota
FOR EACH ROW
BEGIN
    DECLARE v_subject_id INT;                         -- cajita: asignatura del grupo (no viene en NEW)
    DECLARE v_year INT;                               -- cajita: año del grupo (no viene en NEW)
    DECLARE v_count INT;                              -- cajita: cuántas notas tiene ya

    -- Paso 1: ¿de qué asignatura y año es el grupo de la nota nueva?
    SELECT subject_id, academic_year INTO v_subject_id, v_year   -- dos columnas → dos cajitas, en el mismo orden
    FROM `groups`                                     -- están en la tabla groups
    WHERE group_id = NEW.group_id;                    -- del grupo de la nota que entra

    -- Paso 2: ¿cuántas notas tiene ya ese alumno en esa asignatura,
    --         convocatoria y año (en cualquier grupo)?
    SELECT COUNT(*) INTO v_count                      -- cuento filas y lo guardo
    FROM grades g                                     -- en las notas...
    JOIN `groups` gr ON g.group_id = gr.group_id      -- ...unidas a su grupo (para saber asignatura y año)
    WHERE g.student_id = NEW.student_id               -- de ESTE alumno
      AND gr.subject_id = v_subject_id                -- de ESA asignatura
      AND gr.academic_year = v_year                   -- de ESE año
      AND g.exam_call = NEW.exam_call;                -- de ESA convocatoria

    IF v_count > 0 THEN                               -- D: si ya tenía alguna...
        SIGNAL SQLSTATE '45000'                       -- ...error
            SET MESSAGE_TEXT = 'RN17: El alumno ya tiene nota en esa asignatura, convocatoria y año';
    END IF;
END //

-- =====================================================================
-- RN05 · Una nota no puede cambiar de una vez más de 4 puntos.
-- A: no se puede modificar una nota SI cambia más de 4 puntos.
-- B: modificar = BEFORE UPDATE en grades.
-- C: OLD.grade_value = la nota de antes · NEW.grade_value = la nueva.
--    ABS() = diferencia sin signo (vale para subir y para bajar).
--    → tipo ANTES Y DESPUÉS
-- Prueba que debe FALLAR:
--   UPDATE grades SET grade_value = 9.5 WHERE grade_id = 3;   -- 5.4 → 9.5 (+4.1)
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bu_grades_rn05            -- bu = before update
BEFORE UPDATE ON grades                               -- B: antes de MODIFICAR una nota
FOR EACH ROW
BEGIN
    IF ABS(NEW.grade_value - OLD.grade_value) > 4 THEN   -- D: si la diferencia entre la nueva y la vieja pasa de 4...
        SIGNAL SQLSTATE '45000'                          -- ...error
            SET MESSAGE_TEXT = 'RN05: Una nota no puede cambiar más de 4 puntos de golpe';
    END IF;
END //

-- =====================================================================
-- RN03 · Un grupo no puede tener más de 2 profesores.
-- A: no se puede asignar un profesor SI el grupo ya tiene 2.
-- B: asignar profesor = INSERT en teaching_loads.
-- C: el grupo viene en NEW; cuántos profesores tiene ya lo cuenta la
--    función f_count_group_professors (functions.sql).   → tipo CONTAR
--    (sin función sería: SELECT COUNT(*) INTO v_n FROM teaching_loads
--     WHERE group_id = NEW.group_id)
-- Prueba que debe FALLAR:
--   INSERT INTO teaching_loads (professor_id, group_id, credits)
--   VALUES (3, 1, 1.0);   -- el grupo 1 ya tiene a los profesores 1 y 2
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_teaching_loads_rn03
BEFORE INSERT ON teaching_loads                       -- B: al asignar un profesor a un grupo
FOR EACH ROW
BEGIN
    IF f_count_group_professors(NEW.group_id) >= 2 THEN   -- D: si ya tiene 2 o más (el nuevo sería el 3º)...
        SIGNAL SQLSTATE '45000'                           -- ...error
            SET MESSAGE_TEXT = 'RN03: Un grupo no puede tener más de 2 profesores';
    END IF;
END //

-- =====================================================================
-- RN06 · De cada asignatura no puede haber más de 1 grupo de teoría ni
--        más de 2 de laboratorio (en un mismo año académico).
-- A: no se puede crear un grupo SI ya hay 1 de teoría (o 2 de lab) de
--    esa asignatura y año.
-- B: crear grupo = INSERT en groups.
-- C: asignatura, año y actividad vienen en NEW; cuántos hay ya → contar
--    en groups.   → tipo CONTAR (con límite distinto según la actividad)
-- Prueba que debe FALLAR:
--   INSERT INTO `groups` (subject_id, group_name, activity, academic_year)
--   VALUES (11, 'T2', 'Teoría', 2024);   -- IISSI-1 ya tiene T1 en 2024
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_groups_rn06
BEFORE INSERT ON `groups`                             -- B: al crear un grupo (groups entre ` ` por ser palabra reservada)
FOR EACH ROW
BEGIN
    DECLARE v_count INT;                              -- cajita: cuántos grupos iguales hay ya

    SELECT COUNT(*) INTO v_count                      -- cuento los grupos que ya existen...
    FROM `groups`
    WHERE subject_id = NEW.subject_id                 -- ...de esa asignatura
      AND academic_year = NEW.academic_year           -- ...de ese año
      AND activity = NEW.activity;                    -- ...de esa actividad (Teoría / Laboratorio)

    IF (NEW.activity = 'Teoría' AND v_count >= 1)               -- D: ya hay 1 de teoría
       OR (NEW.activity = 'Laboratorio' AND v_count >= 2) THEN  --    o ya hay 2 de laboratorio
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'RN06: Máximo 1 grupo de teoría y 2 de laboratorio por asignatura y año';
    END IF;
END //

-- =====================================================================
-- RN07 · Un alumno solo puede pertenecer a grupos de asignaturas en las
--        que está matriculado.
-- A: no se puede meter a un alumno en un grupo SI no está matriculado
--    en la asignatura de ese grupo.
-- B: meter en grupo = INSERT en students_groups.
-- C: alumno y grupo vienen en NEW; la ASIGNATURA del grupo no → la busco
--    en groups (paso 1); «¿está matriculado?» → f_is_student_enrolled (paso 2).
--    → tipo DATO DE OTRA TABLA + ¿EXISTE?
-- ⚠️ Por esta regla, en PopulateDB.sql las matrículas (students_subjects)
--    tienen que insertarse ANTES que students_groups.
-- Prueba que debe FALLAR (necesita un grupo de otra asignatura):
--   INSERT INTO `groups` (group_id, subject_id, group_name, activity, academic_year)
--   VALUES (50, 12, 'T1', 'Teoría', 2024);           -- grupo de MD
--   INSERT INTO students_groups (student_id, group_id) VALUES (6, 50);
--                                                    -- el 6 no está matriculado en MD
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_students_groups_rn07
BEFORE INSERT ON students_groups                      -- B: al meter a un alumno en un grupo
FOR EACH ROW
BEGIN
    DECLARE v_subject_id INT;                         -- cajita: asignatura del grupo

    SELECT subject_id INTO v_subject_id               -- paso 1: ¿de qué asignatura es el grupo?
    FROM `groups`
    WHERE group_id = NEW.group_id;                    -- el grupo al que se quiere meter

    IF NOT f_is_student_enrolled(NEW.student_id, v_subject_id) THEN   -- paso 2 / D: si NO está matriculado...
        SIGNAL SQLSTATE '45000'                                        -- ...error
            SET MESSAGE_TEXT = 'RN07: El alumno no está matriculado en la asignatura del grupo';
    END IF;
END //

-- =====================================================================
-- RN04 · Un alumno no puede estar en más de un grupo de teoría ni en más
--        de un grupo de laboratorio de cada asignatura (en un mismo año).
-- A: no se puede meter a un alumno en un grupo SI ya está en otro grupo
--    del mismo tipo, asignatura y año.
-- B: INSERT en students_groups.
-- C: del grupo nuevo necesito asignatura, actividad y año (paso 1, en
--    groups); luego cuento en cuántos grupos así está ya (paso 2).
--    → tipo DATO DE OTRA TABLA + CONTAR
-- Prueba que debe FALLAR:
--   INSERT INTO students_groups (student_id, group_id) VALUES (6, 3);
--                     -- el 6 ya está en L1 (grupo 2); el 3 es L2 de IISSI-1
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_students_groups_rn04
BEFORE INSERT ON students_groups
FOR EACH ROW
BEGIN
    DECLARE v_subject_id INT;                         -- cajita: asignatura del grupo nuevo
    DECLARE v_activity VARCHAR(15);                   -- cajita: Teoría / Laboratorio
    DECLARE v_year INT;                               -- cajita: año del grupo
    DECLARE v_count INT;                              -- cajita: en cuántos grupos así está ya

    SELECT subject_id, activity, academic_year        -- paso 1: tres datos del grupo nuevo...
      INTO v_subject_id, v_activity, v_year           -- ...en tres cajitas, en el mismo orden
    FROM `groups`
    WHERE group_id = NEW.group_id;

    SELECT COUNT(*) INTO v_count                      -- paso 2: cuento sus grupos...
    FROM students_groups sg                           -- (en qué grupos está cada alumno)
    JOIN `groups` gr ON sg.group_id = gr.group_id     -- unido a groups para ver asignatura/actividad/año
    WHERE sg.student_id = NEW.student_id              -- de ESTE alumno
      AND gr.subject_id = v_subject_id                -- de la misma asignatura
      AND gr.activity = v_activity                    -- del mismo tipo
      AND gr.academic_year = v_year;                  -- del mismo año

    IF v_count >= 1 THEN                              -- D: si ya está en uno así...
        SIGNAL SQLSTATE '45000'                       -- ...error
            SET MESSAGE_TEXT = 'RN04: El alumno ya está en un grupo de ese tipo de esa asignatura';
    END IF;
END //

-- =====================================================================
-- RN08 · Un alumno no puede acceder por Selectividad con menos de 16 años.
-- A: no se puede crear un alumno SI accede por Selectividad y tiene < 16.
-- B: INSERT en students.
-- C: el método de acceso viene en NEW, pero la EDAD está en otra tabla
--    (people) → la busco.   → tipo DATO DE OTRA TABLA
-- ℹ️ La RN12 (edad entre 16 y 70) ya impide edades < 16, así que este
--    trigger es una segunda protección.
-- =====================================================================
CREATE OR REPLACE TRIGGER t_bi_students_rn08
BEFORE INSERT ON students                             -- B: al crear un alumno
FOR EACH ROW
BEGIN
    DECLARE v_age INT;                                -- cajita: edad (no viene en NEW)

    SELECT age INTO v_age                             -- la edad está en people
    FROM people
    WHERE person_id = NEW.student_id;                 -- el id del alumno ES el id de su persona

    IF NEW.access_method = 'Selectividad' AND v_age < 16 THEN   -- D: las dos cosas a la vez
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'RN08: No se puede acceder por Selectividad con menos de 16 años';
    END IF;
END //

DELIMITER ;                                           -- volvemos a ; como fin de orden (con espacio)

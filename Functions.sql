-- =====================================================================
-- Autor: Rubén Álvarez Rubio
-- Descripción: Lab 5 · Funciones (functions.sql)
-- Orden: CreateDB.sql → PopulateDB.sql → functions.sql → triggers.sql
-- =====================================================================

/* =====================================================================
   CÓMO HACER UNA FUNCIÓN (léelo con el enunciado delante)
   =====================================================================

   ¿QUÉ ES?
     Una CALCULADORA: recibe unos datos, calcula algo y DEVUELVE UN SOLO
     VALOR. Se usa dentro de un SELECT, como AVG() o COUNT():
         SELECT f_student_average(6);
     (No se usa con CALL: eso es para los procedimientos.)

   FUNCIÓN vs PROCEDIMIENTO
     Función       → devuelve 1 valor con RETURN · se usa en un SELECT
                     · sirve para CALCULAR o COMPROBAR
     Procedimiento → se ejecuta con CALL · sirve para HACER cosas
                     (INSERT, UPDATE, DELETE)

   ---------------------------------------------------------------------
   PASO A PASO
   ---------------------------------------------------------------------
   1. NOMBRE Y PARÁMETROS
      El enunciado dice «que reciba X e Y» → f_nombre(p_x TIPO, p_y TIPO).
      Mira las pruebas: f(6, 2024) → el 6 es un alumno, el 2024 un año.
      En las funciones los parámetros van SIN «IN». El último SIN coma.

   2. ¿QUÉ TIPO DEVUELVE?  (RETURNS y el DECLARE del resultado, iguales)
        número entero (créditos 6/12, cuántos hay)    → INT
        número con decimales (7.5, una media, euros)  → DECIMAL(4,2) / (8,2)
        sí o no                                       → BOOLEAN
        un texto                                      → VARCHAR(20)
      ⚠️ Si el resultado lleva decimales y pones INT, se redondea y sale mal.

   3. EL CÁLCULO (lo único que hay que pensar de verdad)
      TRUCO: escríbelo primero como CONSULTA NORMAL con números fijos
      (por ejemplo, alumno 6 y año 2024), ejecútala y comprueba que sale
      lo esperado. Cuando esté bien:
        · añade  INTO v_resultado  justo después de lo que va en el SELECT
        · cambia los números fijos por los parámetros (= 6 → = p_student_id)
      ⚠️ Dentro de la función NUNCA números fijos: siempre los p_...
      Para saber qué tablas unir: ¿qué dato necesito? → ¿en qué tabla
      está? Une solo esas, por la columna que comparten:
        nota → grupo → asignatura:
          grades g JOIN `groups` gr ON g.group_id = gr.group_id
                   JOIN subjects s ON gr.subject_id = s.subject_id

   4. «SI NO HAY NINGUNO, DEVUELVA 0»
      SUM y AVG devuelven NULL si no hay filas → COALESCE(SUM(...), 0)

   5. RETURN v_resultado

   ---------------------------------------------------------------------
   «SI EL ENUNCIADO DICE...» → «...ESCRIBES»
   ---------------------------------------------------------------------
   «total», «suma»                   → COALESCE(SUM(col), 0)
   «media» (redondeada a 2)          → ROUND(AVG(col), 2)  (con COALESCE si «0 si no hay»)
   «cuántos»                         → COUNT(*)
   «la mejor / la peor»              → MAX(col) / MIN(col)
   «una cantidad por un precio»      → SUM(col1 * col2)
   «de ese año» y tienes una FECHA   → YEAR(fecha) = p_year
   «cada X cuenta una sola vez»      → WHERE id IN (SELECT ... )    (ver f_student_passed_credits)
   «¿está / existe?»                 → RETURNS BOOLEAN + RETURN EXISTS (SELECT 1 ...)
   «devuelva el texto A, B o C»      → IF ... THEN RETURN 'A';
                                       ELSEIF ... THEN RETURN 'B';
                                       ELSE RETURN 'C';
                                       END IF;
   Ojo si hay dos columnas con el mismo nombre en tablas distintas
   (por ejemplo credits en subjects y en teaching_loads): usa la que
   dice el enunciado.

   ---------------------------------------------------------------------
   PIEZAS FIJAS (copia-pega)
   ---------------------------------------------------------------------
     DELIMITER //
     CREATE OR REPLACE FUNCTION f_nombre(p_dato1 INT, p_dato2 INT)
     RETURNS TIPO                       ← con S: QUÉ TIPO devuelve
     BEGIN
         DECLARE v_resultado TIPO;
         SELECT ... INTO v_resultado FROM ... WHERE ... = p_dato1;
         RETURN v_resultado;            ← sin S: devuelve EL VALOR
     END //
     DELIMITER ;

   CÓMO PROBARLA (varias de golpe, cada una en una columna):
     SELECT f(6, 2024) AS a, f(16, 2024) AS b, f(9999, 2024) AS c;

   ---------------------------------------------------------------------
   ANTES DE EJECUTAR, REVISA
   ---------------------------------------------------------------------
   [ ] Dentro, los p_ y no números fijos
   [ ] RETURN de la cajita que has declarado (mismo nombre)
   [ ] DECLARE con tipo · RETURNS y DECLARE del mismo tipo
   [ ] COALESCE si el enunciado dice «0 si no hay»
   [ ] Sin coma después del último parámetro
   [ ] ; al final del SELECT ... INTO · DELIMITER ; con espacio
   ===================================================================== */

USE grados;

DELIMITER //                                          -- dentro de cada función hay ; → el fin de orden pasa a ser //

-- =====================================================================
-- f_student_average(alumno) → nota media del alumno
-- Tipo de cálculo: una MEDIA (AVG) sobre una sola tabla.
-- Uso:  SELECT f_student_average(6);
--       SELECT person_id, first_name, f_student_average(person_id) AS media
--       FROM people WHERE person_id BETWEEN 6 AND 10;
-- Devuelve NULL si el alumno no tiene notas (para devolver 0 habría que
-- poner COALESCE(AVG(grade_value), 0)).
-- =====================================================================
CREATE OR REPLACE FUNCTION f_student_average(p_student_id INT)   -- recibe un alumno (sin IN)
RETURNS DECIMAL(4,2)                                  -- devuelve un número con 2 decimales (ej. 7.20)
BEGIN
    DECLARE v_average DECIMAL(4,2);                   -- cajita para el resultado, MISMO tipo que RETURNS

    SELECT AVG(grade_value) INTO v_average            -- calculo la media y la guardo en la cajita
    FROM grades                                       -- de las notas...
    WHERE student_id = p_student_id;                  -- ...del alumno que recibe (parámetro, no un número fijo)

    RETURN v_average;                                 -- devuelvo la cajita
END //

-- =====================================================================
-- f_is_student_enrolled(alumno, asignatura) → ¿está matriculado?
-- Tipo de cálculo: ¿EXISTE? → devuelve TRUE (1) o FALSE (0).
-- La usa el trigger de la RN07.
-- Uso:  SELECT f_is_student_enrolled(6, 11);   → 1
--       SELECT f_is_student_enrolled(6, 12);   → 0
-- =====================================================================
CREATE OR REPLACE FUNCTION f_is_student_enrolled(p_student_id INT, p_subject_id INT)   -- recibe alumno y asignatura
RETURNS BOOLEAN                                       -- devuelve sí/no
BEGIN
    RETURN EXISTS (                                   -- TRUE si la consulta de dentro encuentra alguna fila
        SELECT 1                                      -- da igual qué columna: solo importa si hay fila
        FROM students_subjects                        -- en las matrículas...
        WHERE student_id = p_student_id               -- ...de este alumno
          AND subject_id = p_subject_id               -- ...en esta asignatura
    );
END //

-- =====================================================================
-- f_is_student_in_group(alumno, grupo) → ¿el alumno está en ese grupo?
-- Tipo de cálculo: ¿EXISTE?. La usa el trigger de la RN02.
-- Uso:  SELECT f_is_student_in_group(6, 1);   → 1
--       SELECT f_is_student_in_group(6, 3);   → 0
-- =====================================================================
CREATE OR REPLACE FUNCTION f_is_student_in_group(p_student_id INT, p_group_id INT)     -- recibe alumno y grupo
RETURNS BOOLEAN                                       -- devuelve sí/no
BEGIN
    RETURN EXISTS (                                   -- ¿hay alguna fila...
        SELECT 1
        FROM students_groups                          -- ...en la tabla de alumnos-grupos...
        WHERE student_id = p_student_id               -- ...con este alumno...
          AND group_id = p_group_id                   -- ...y este grupo?
    );
END //

-- =====================================================================
-- f_count_group_professors(grupo) → cuántos profesores tiene el grupo
-- Tipo de cálculo: CONTAR (COUNT). La usa el trigger de la RN03.
-- Uso:  SELECT f_count_group_professors(1);   → 2
-- =====================================================================
CREATE OR REPLACE FUNCTION f_count_group_professors(p_group_id INT)   -- recibe un grupo
RETURNS INT                                           -- devuelve un número entero
BEGIN
    DECLARE v_total INT;                              -- cajita para el resultado

    SELECT COUNT(*) INTO v_total                      -- cuento filas y lo guardo
    FROM teaching_loads                               -- cada fila = un profesor en un grupo
    WHERE group_id = p_group_id;                      -- solo las de este grupo

    RETURN v_total;                                   -- devuelvo el número
END //

-- =====================================================================
-- f_student_passed_credits(alumno, año) → créditos aprobados en ese año
-- Tipo de cálculo: SUMA con varias tablas, «cada asignatura una vez» y
-- «0 si no hay».
-- Una asignatura está aprobada si tiene alguna nota >= 5 (en cualquier
-- convocatoria) y sus créditos cuentan UNA sola vez.
-- Cómo funciona:
--   · La subconsulta saca la LISTA de asignaturas en las que el alumno
--     tiene alguna nota >= 5 en grupos de ese año.
--   · IN (lista): cada asignatura cuenta una vez aunque tenga varias
--     notas aprobadas (con un JOIN directo se sumaría varias veces).
--   · COALESCE(..., 0): si no hay ninguna, SUM daría NULL → devuelvo 0.
-- Uso:  SELECT f_student_passed_credits(6, 2024);   → 36 (con populate_db2)
-- =====================================================================
CREATE OR REPLACE FUNCTION f_student_passed_credits(p_student_id INT, p_academic_year INT)   -- recibe alumno y año
RETURNS INT                                           -- los créditos de asignatura son enteros (6, 12)
BEGIN
    DECLARE v_credits INT;                            -- cajita para el resultado

    SELECT COALESCE(SUM(s.credits), 0) INTO v_credits -- sumo créditos (0 si no hay) y lo guardo
    FROM subjects s                                   -- los créditos están en subjects
    WHERE s.subject_id IN (                           -- solo de las asignaturas de esta lista:
        SELECT gr.subject_id                          --   la asignatura...
        FROM grades g                                 --   ...de cada nota...
        JOIN `groups` gr ON g.group_id = gr.group_id  --   (nota → su grupo → su asignatura y año)
        WHERE g.student_id = p_student_id             --   ...del alumno que recibe
          AND gr.academic_year = p_academic_year      --   ...del año que recibe
          AND g.grade_value >= 5                      --   ...que esté aprobada
    );

    RETURN v_credits;                                 -- devuelvo el total
END //

DELIMITER ;                                           -- volvemos a ; (con espacio)

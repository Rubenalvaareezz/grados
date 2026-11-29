USE grados;
DELIMITER //
#procedimiento 3
#Borrar todas las notas de un alumno por su dni
CREATE OR REPLACE PROCEDURE p_delete_student_grades( #nombre el procedimiento
	IN p_student_dni CHAR(9) #dato que recibe(o no)
	)
BEGIN #empieza el cuerpo
	DECLARE v_student_id INT; #variables internas(si son necesarias)
	SELECT s.student_id INTO v_student_id #busca el id de ese s.student con su dni y lo guarda en la variable
	FROM people p
	JOIN students s ON s.student_id = p.person_id #une las tablas de students y people
	WHERE p.dni = p_student_dni;	#y loas une solo cuando p.dni = al de la variable anterior
	DELETE FROM grades WHERE student_id = v_student_id; #elimina las notas
END //
#Procedimiento 2
#Borra todo los datos PRIMERO tablas hijas, SEGUNDO tablas padre
CREATE OR REPLACE PROCEDURE p_delete_all_data()
BEGIN
	DELETE FROM grades;
	DELETE FROM teaching_loads;
	DELETE FROM students_groups;
	DELETE FROM students_subjects;
	DELETE FROM `groups`;
	DELETE FROM subjects;
	DELETE FROM students;
	DELETE FROM professors;
	DELETE FROM degrees;
	DELETE FROM people;
END //

#Procedimiento 3
CREATE OR REPLACE PROCEDURE p_student_average( #Creamos el procedimiento
	IN p_student_id INT, #variable interna, entrada el valor que me dan
	OUT p_average DECIMAL(4,2) #Un parametro OUT sirve para devolver un valor, se recoge fuera con una variable usuario @
										#Como se usa : CALL p_student_average(6, @media); calcula  y lo deja en @media
										#SELECT @media; muestra lo que hay en @media
										#si el alumno no tiene nota salue NULL
)
BEGIN
	SELECT AVG(grade_value) INTO p_average#calcula la media y la pone en p_average
	FROM grades
	WHERE student_id = p_student_id; #cuando el student id = la variable q nos dan
END //



DELIMITER ;

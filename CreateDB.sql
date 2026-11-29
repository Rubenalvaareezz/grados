
DROP DATABASE IF EXISTS grados;
CREATE DATABASE grados;
USE grados;

SET FOREIGN_KEY_CHECKS = 0;
DROP TABLE IF EXISTS people;
DROP TABLE IF EXISTS professors;
DROP TABLE IF EXISTS students;
DROP TABLE IF EXISTS degrees;
DROP TABLE IF EXISTS subjects;
DROP TABLE IF EXISTS groups;
DROP TABLES IF EXISTS students_groups;
DROP TABLE IF EXISTS grades;
DROP TABLE IF EXISTS students_subjects;
DROP TABLE IF EXISTS teaching_loads;
SET FOREIGN_KEY_CHECKS = 1;

CREATE TABLE people (
	person_id	INT AUTO_INCREMENT,
	dni			CHAR(9)			NOT NULL,
	first_name	VARCHAR(100)	NOT NULL,
	last_name 	VARCHAR(150) 	NOT NULL,
	age			TINYINT			NOT NULL,
	email 		VARCHAR(255)	NOT NULL,
	PRIMARY KEY(person_id)
);
CREATE TABLE professors (
	professor_id INT,
	category 		VARCHAR(30) NOT NULL,
	PRIMARY KEY(professor_id),
	FOREIGN KEY (professor_id) REFERENCES people(person_id)
);
CREATE TABLE students (
	student_id	INT,
	access_method 		VARCHAR(20) NOT NULL,
	PRIMARY KEY(student_id),
	FOREIGN KEY(student_id) REFERENCES people(person_id)
	);
CREATE TABLE degrees(
	degree_id INT AUTO_INCREMENT,
	degree_name VARCHAR(100) NOT NULL,
	duration_years TINYINT NOT NULL,
	PRIMARY KEY(degree_id)
	);
CREATE TABLE subjects(
	subject_id INT AUTO_INCREMENT,
	degree_id INT NOT NULL,
	subject_name VARCHAR(120) NOT NULL,
	acronym VARCHAR(12) NOT NULL,
	credits TINYINT NOT NULL,
	course TINYINT NOT NULL,
	subject_type VARCHAR(30) NOT NULL,
	PRIMARY KEY(subject_id),
	FOREIGN KEY(degree_id) REFERENCES degrees(degree_id)
	);
CREATE TABLE groups(
	group_id INT AUTO_INCREMENT,
	subject_id INT NOT NULL,
	group_name VARCHAR(100) NOT NULL,
	activity VARCHAR(120) NOT NULL,
	academic_year YEAR NOT NULL,
	PRIMARY KEY(group_id),
	FOREIGN KEY(subject_id) REFERENCES subjects(subject_id) ON DELETE CASCADE	
	);
CREATE TABLE students_groups (
	student_group_id INT AUTO_INCREMENT,
	student_id INT NOT NULL,
	group_id INT NOT NULL,
	PRIMARY KEY(student_group_id),
	CONSTRAINT uq_students_groups UNIQUE (student_id,group_id),
	FOREIGN KEY(student_id) REFERENCES students(student_id),
	FOREIGN KEY(group_id) REFERENCES groups(group_id)
	);
CREATE TABLE grades(
	grade_id INT AUTO_INCREMENT,
	student_id INT NOT NULL,
	group_id INT NOT NULL,
	grade_value DECIMAL(4,2) NOT NULL,
	exam_call VARCHAR(20) NOT NULL,
	with_honors BOOLEAN NOT NULL DEFAULT 0,
	PRIMARY KEY(grade_id),
	FOREIGN KEY (student_id) REFERENCES students(student_id),
	FOREIGN KEY (group_id) REFERENCES groups(group_id)
	);
CREATE TABLE students_subjects(
	student_subject_id INT AUTO_INCREMENT,
	student_id INT  NOT NULL,
	subject_id INT NOT NULL,
	PRIMARY KEY(student_subject_id),
	CONSTRAINT uq_student_subjects UNIQUE (student_id, subject_id),
	FOREIGN KEY (student_id) REFERENCES students(student_id),
	FOREIGN KEY (subject_id) REFERENCES subjects(subject_id)
	);
CREATE TABLE teaching_loads(
	teaching_load_id INT AUTO_INCREMENT,
	professor_id INT NOT NULL,
	group_id INT NOT NULL,
	credits DECIMAL(4,1) NOT NULL,
	PRIMARY KEY (teaching_load_id),
	CONSTRAINT uq_teaching_loads UNIQUE (professor_id,group_id),
	FOREIGN KEY (professor_id) REFERENCES professors(professor_id),
	FOREIGN KEY (group_id) REFERENCES groups(group_id)
	);
#AHORA LAS RESTRICCIONES
ALTER TABLE people
	ADD CONSTRAINT ck_people_rn12_age CHECK (age BETWEEN 16 AND 70),
	ADD CONSTRAINT ck_peopel_rn14_dni CHECK (dni REGEXP '^[0-9]{8}[A-Za-z]$'),
	ADD CONSTRAINT uq_people_dni UNIQUE(dni),
	ADD CONSTRAINT uq_people_email UNIQUE(email);
ALTER TABLE professors
	ADD CONSTRAINT ck_professors_category CHECK(
		category IN('Ayudante','AyudanteDoctor','Titular','Catedrático')
		);
	
ALTER TABLE students
	ADD CONSTRAINT ck_students_access_method CHECK( 
		access_method IN('Selectividad','Ciclo','Mayor','Titulado','Extranjero'));
		
ALTER TABLE degrees
	ADD CONSTRAINT ck_degrees_rn13_duration_years CHECK(duration_years BETWEEN 3 AND 6),
	ADD CONSTRAINT uq_degrees_name UNIQUE(degree_name);
	
ALTER TABLE subjects
	ADD CONSTRAINT ck_subjects_type CHECk(
		subject_type IN('Obligatoria','Optativa','Formación Básica')),
	ADD CONSTRAINT ck_subjects_rn10_credits CHECK(credits IN(6,12)),
	ADD CONSTRAINT ck_subjects_rn16_course CHECK(course BETWEEN 1 AND 6),
	ADD CONSTRAINT uq_subject_name UNIQUE (subject_name),
	ADD CONSTRAINT uq_subject_acronym UNIQUE(acronym);

ALTER TABLE groups
	ADD CONSTRAINT ck_activity CHECK(
		activity IN('Teoría','Laboratorio')),
	ADD CONSTRAINT uq_groups_name UNIQUE(subject_id, group_name, academic_year),
	ADD CONSTRAINT ck_groups_rn15_academic_year CHECK (academic_year BETWEEN 2000 AND 2100);	

ALTER TABLE teaching_loads
	ADD CONSTRAINT ck_credits CHECK (credits > 0);

ALTER TABLE grades
	ADD CONSTRAINT ck_exam_call CHECK (
		exam_call IN('Primera','Segunda','Tercera','Extraordinaria')),
	ADD CONSTRAINT ck_grades_rn01_with_honors CHECK(with_honors = 0 OR grade_value >= 9),
	ADD CONSTRAINT ck_grades_rn11_grade_value CHECK(grade_value BETWEEN 0 AND 10);
	

	
	

	
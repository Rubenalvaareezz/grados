/* Delimitador cambiado a ; */
/* Conectando a 127.0.0.1 por MariaDB or MySQL (TCP/IP), usuario iissi_user, usando contraseña: Yes ... */
SELECT CONNECTION_ID();
SHOW VARIABLES;
/* Changing character set from utf8mb4 to utf8mb4 */
/* Juego de caracteres: utf8mb4 */
SHOW /*!50002 GLOBAL */ STATUS;
SELECT NOW();
/* Conectado. ID de Hilo: 21 */
/* Reading function definitions from C:\Program Files\HeidiSQL\functions-mariadb.ini */
SHOW TABLES FROM `information_schema`;
SHOW DATABASES;
SHOW OPEN TABLES FROM grados WHERE in_use!=0;
USE `grados`;
/* Entrando a la sesión "iissi_user" */
SELECT `DEFAULT_COLLATION_NAME` FROM `information_schema`.`SCHEMATA` WHERE `SCHEMA_NAME`='grados';
SHOW TABLE STATUS FROM `grados`;
SHOW FUNCTION STATUS WHERE LOWER(Db) = LOWER('grados');
SHOW PROCEDURE STATUS WHERE LOWER(Db) = LOWER('grados');
SHOW TRIGGERS FROM `grados`;
SELECT *, EVENT_SCHEMA AS `Db`, EVENT_NAME AS `Name` FROM INFORMATION_SCHEMA.`EVENTS` WHERE EVENT_SCHEMA='grados';
/* Cargando archivo "C:\Users\ruben\AppData\Roaming\HeidiSQL\Backups\query-tab-2026-11-16_16-09-41-255.sql" (23 B) en pestaña de consulta #1 */
/* Cargando archivo "C:\Users\ruben\grados\CreateDB.sql" (4,9 KiB) en pestaña de consulta #2 */
/* Cargando archivo "C:\Users\ruben\grados\Populate_db2.sql" (5,1 KiB) en pestaña de consulta #3 */
/* Cargando archivo "C:\Users\ruben\grados\PopulateDB.sql" (7,3 KiB) en pestaña de consulta #4 */
/* Cargando archivo "C:\Users\ruben\AppData\Roaming\HeidiSQL\Backups\query-tab-2026-11-23_16-19-35-134.sql" (4,7 KiB) en pestaña de consulta #5 */
/* Cargando archivo "C:\Users\ruben\grados\queries.sql" (11,9 KiB) en pestaña de consulta #6 */
/* Cargando archivo "C:\Users\ruben\AppData\Roaming\HeidiSQL\Backups\query-tab-2026-11-29_20-11-41-329.sql" (252 B) en pestaña de consulta #7 */
/* Cargando archivo "C:\Users\ruben\AppData\Roaming\HeidiSQL\Backups\query-tab-2026-11-29_22-28-14-704.sql" (973 B) en pestaña de consulta #8 */
/*  Escalando controles a DPI de pantalla: 150% */
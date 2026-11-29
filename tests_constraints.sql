USE grados;
CREATE OR REPLACE TABLE test_results (
	test_id VARCHAR(20) PRIMARY KEY, #código de test: 'RN01','RN09'...
	test_name VARCHAR(200) NOT NULL, #nombre corto del test
	test_message VARCHAR(500) NOT NULL, #mensaje explicativo
	test_status ENUM('PASS','FAIL') NOT NULL, #resultado: solo puede ser pass o fail
	execution_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP #cuando se ejecutó(se pone solo)
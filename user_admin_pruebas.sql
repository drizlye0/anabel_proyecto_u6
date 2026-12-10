-- Prueba valida (user_admin)
CREATE TABLE talleres.test_admin (id integer);

-- Prueba invalida (user_admin)
DROP SCHEMA talleres_test;
-- Anteriormente, se creo otro esquema y el unico que tiene permisos
-- para operarlo es el user neondb_owner;
-- CREATE SCHEMA talleres_test AUTHORIZATION neondb_owner;


-- Cleanup
DROP TABLE talleres.test_admin;
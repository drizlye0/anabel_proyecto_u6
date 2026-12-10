SELECT *
FROM pg_roles 
ORDER BY rolname;

CREATE ROLE administrador;
CREATE ROLE operador;
CREATE ROLE consultor;

GRANT USAGE, CREATE ON SCHEMA talleres
TO administrador;

GRANT ALL PRIVILEGES ON ALL TABLES 
IN SCHEMA talleres TO administrador;

GRANT USAGE ON SCHEMA talleres TO operador;

GRANT SELECT, INSERT, UPDATE 
ON talleres.historial,
   talleres.inscripciones,
   talleres.talleres,
   talleres.participantes
TO operador;

GRANT SELECT, INSERT, UPDATE
ON talleres.historial
TO operador;

GRANT USAGE ON SCHEMA talleres TO consultor;

GRANT SELECT ON talleres.v_inscripciones_activas
TO consultor;

CREATE USER user_admin WITH PASSWORD 'XySmga2$M3zl';
CREATE USER user_operador WITH PASSWORD 'XySmga2$M3zl';
CREATE USER user_consultor WITH PASSWORD 'XySmga2$M3zl';

GRANT administrador TO user_admin;
GRANT operador TO user_operador;
GRANT consultor TO user_consultor;

REVOKE CREATE ON SCHEMA talleres FROM public;
REVOKE ALL ON ALL TABLES IN SCHEMA talleres FROM public;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA talleres FROM public;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA talleres FROM public;

ALTER DEFAULT PRIVILEGES IN SCHEMA talleres
REVOKE EXECUTE ON FUNCTIONS FROM public;

CREATE SCHEMA talleres_test AUTHORIZATION neondb_owner;
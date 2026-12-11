-- =====================================================================
-- MASTER SCRIPT: schema "talleres" (PostgreSQL)
-- Rebuilds: schema, tables, view, seed data, functions, procedures,
-- triggers, roles, users and privileges.
-- Sources: sql_scripts/unidad1y2.sql, unidad3.sql, unidad4.sql, unidad5.sql
-- Test scripts are excluded. Intended for a fresh database.
-- To start over (DESTROYS all data in the schema):
--   DROP SCHEMA IF EXISTS talleres CASCADE;
-- =====================================================================


-- =====================================================================
-- 1. SCHEMA
-- =====================================================================
CREATE SCHEMA IF NOT EXISTS talleres;
CREATE SCHEMA IF NOT EXISTS talleres_test;


-- =====================================================================
-- 2. TABLES (final state, including later ALTERs)
-- =====================================================================
CREATE TABLE talleres.talleres (
	id          INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	nombre      VARCHAR(60) NOT NULL,
	cupo_maximo INTEGER NOT NULL
		CONSTRAINT chk_cupo CHECK (cupo_maximo > 0),
	CONSTRAINT uq_talleres_nombre UNIQUE (nombre)
);

CREATE TABLE talleres.participantes (
	id        INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	nombre    VARCHAR(60) NOT NULL,
	matricula VARCHAR(20) NOT NULL
);

CREATE TABLE talleres.inscripciones (
	id                INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	taller_id         INTEGER NOT NULL REFERENCES talleres.talleres (id),
	participante_id   INTEGER NOT NULL REFERENCES talleres.participantes (id),
	fecha_inscripcion VARCHAR(30) NOT NULL,
	estado            VARCHAR(20) NOT NULL DEFAULT 'activo'
);

-- fecha is timestamptz and estado_anterior is nullable (fixes applied after
-- unidad1y2.sql: varchar(20) overflowed and ALTA has no previous state).
CREATE TABLE talleres.historial (
	id               INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
	inscripciones_id INTEGER NOT NULL REFERENCES talleres.inscripciones (id),
	operacion        VARCHAR(30) NOT NULL,
	fecha            TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
	estado_anterior  VARCHAR(25),
	estado_nuevo     VARCHAR(25) NOT NULL
);

-- Concurrency lab table (unidad4.sql)
CREATE TABLE talleres.taller_bd (
	no_lista INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY
		CONSTRAINT chk_lista CHECK (no_lista <= 3),
	nombre   VARCHAR(60) NOT NULL,
	cupo     INTEGER GENERATED ALWAYS AS IDENTITY
		CONSTRAINT chk_cupo_bd CHECK (cupo <= 3)
);


-- =====================================================================
-- 3. VIEW
-- The definition is not in any script; rebuilt from the live catalog,
-- which shows a single column "id". Adjust if the original differs.
-- =====================================================================
CREATE OR REPLACE VIEW talleres.v_inscripciones_activas AS
SELECT i.id
  FROM talleres.inscripciones i
 WHERE i.estado = 'activo';


-- =====================================================================
-- 4. SEED DATA (loaded before the triggers, as in the original order)
-- =====================================================================
INSERT INTO talleres.talleres (nombre, cupo_maximo) VALUES
	('Taller de base de datos', 30),
	('Taller de desarrollo de software', 40),
	('Taller de electronica', 25),
	('Taller de ciberseguridad', 35),
	('Taller de gastronomia', 45);

INSERT INTO talleres.participantes (nombre, matricula) VALUES
	('Carlos Ponce', '24512410'),
	('Daniel Rodriguez', '20391831'),
	('Mariana Martinez', '31941284'),
	('Alexander Rodriguez', '19483129'),
	('Jose Guadalupe', '31941284');

INSERT INTO talleres.inscripciones (taller_id, participante_id, fecha_inscripcion, estado) VALUES
	(1, 1, '25/08/2026', 'activo'),
	(2, 2, '26/08/2026', 'activo'),
	(3, 3, '23/08/2026', 'finalizado'),
	(4, 4, '1/09/2026',  'activo'),
	(5, 5, '28/08/2026', 'finalizado');

INSERT INTO talleres.historial (inscripciones_id, operacion, estado_anterior, estado_nuevo) VALUES
	(1, 'cancelacion', 'activo',     'finalizado'),
	(2, 'activacion',  'finalizado', 'activo'),
	(3, 'cancelacion', 'activo',     'finalizado'),
	(4, 'cancelacion', 'activo',     'finalizado'),
	(5, 'activacion',  'finalizado', 'activo'),
	(5, 'cancelacion', 'activo',     'finalizado');

INSERT INTO talleres.taller_bd (nombre) VALUES
	('Carlos Ponce'),
	('Juanolo Perez');


-- =====================================================================
-- 5. FUNCTIONS, PROCEDURES AND TRIGGERS (unidad5.sql)
-- =====================================================================
CREATE OR REPLACE FUNCTION talleres.fn_cupos_restantes(p_id_taller INTEGER)
RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
	v_cupo_total INTEGER;
	v_inscripciones_activas INTEGER;
BEGIN
	SELECT t.cupo_maximo
	  INTO v_cupo_total
	  FROM talleres.talleres t
	 WHERE t.id = p_id_taller;

	IF NOT FOUND THEN
		RAISE EXCEPTION 'No existe el taller %', p_id_taller;
	END IF;

	SELECT COUNT(*)
	  INTO v_inscripciones_activas
	  FROM talleres.inscripciones i
	 WHERE i.taller_id = p_id_taller
	   AND i.estado = 'activo';

	RETURN GREATEST(v_cupo_total - v_inscripciones_activas, 0);
END;
$$;


CREATE OR REPLACE PROCEDURE talleres.sp_registrar_inscripcion(
	p_id_taller INTEGER,
	p_id_participante INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
	v_estado_actual TEXT;
	v_cupos_restantes INTEGER;
BEGIN
	-- Evita sobreventa de cupos en concurrencia
	PERFORM 1
	  FROM talleres.talleres t
	 WHERE t.id = p_id_taller
	 FOR UPDATE;

	IF NOT FOUND THEN
		RAISE EXCEPTION 'No existe el taller %', p_id_taller;
	END IF;

	SELECT i.estado
	  INTO v_estado_actual
	  FROM talleres.inscripciones i
	 WHERE i.taller_id = p_id_taller
	   AND i.participante_id = p_id_participante
	 ORDER BY i.id DESC
	 LIMIT 1;

	IF FOUND THEN
		IF v_estado_actual = 'activo' THEN
			RAISE EXCEPTION 'El participante % ya tiene una inscripcion activa en el taller %', p_id_participante, p_id_taller;
		ELSIF v_estado_actual = 'pendiente' THEN
			RAISE EXCEPTION 'El participante % ya tiene una inscripcion pendiente en el taller %', p_id_participante, p_id_taller;
		ELSIF v_estado_actual = 'cancelado' THEN
			UPDATE talleres.inscripciones i
			   SET estado = 'activo',
				   fecha_inscripcion = CURRENT_TIMESTAMP
			 WHERE i.taller_id = p_id_taller
			   AND i.participante_id = p_id_participante
			   AND i.estado = 'cancelado';
			RETURN;
		ELSIF v_estado_actual = 'finalizado' THEN
			RAISE EXCEPTION 'No se puede reinscribir una inscripcion finalizada (%). Cree una nueva inscripcion segun la regla de negocio', v_estado_actual;
		ELSE
			RAISE EXCEPTION 'Estado invalido (%) para participante % en taller %', v_estado_actual, p_id_participante, p_id_taller;
		END IF;
	END IF;

	v_cupos_restantes := talleres.fn_cupos_restantes(p_id_taller);

	IF v_cupos_restantes <= 0 THEN
		RAISE EXCEPTION 'No hay cupos disponibles para el taller %', p_id_taller;
	END IF;

	INSERT INTO talleres.inscripciones (
		taller_id,
		participante_id,
		estado,
		fecha_inscripcion
	)
	VALUES (
		p_id_taller,
		p_id_participante,
		'activo',
		CURRENT_TIMESTAMP
	);
END;
$$;


CREATE OR REPLACE PROCEDURE talleres.sp_cancelar_inscripcion(
	p_id_taller INTEGER,
	p_id_participante INTEGER
)
LANGUAGE plpgsql
AS $$
DECLARE
	v_id_inscripcion INTEGER;
	v_estado_actual TEXT;
BEGIN
	SELECT i.id, i.estado
	  INTO v_id_inscripcion, v_estado_actual
	  FROM talleres.inscripciones i
	 WHERE i.taller_id = p_id_taller
	   AND i.participante_id = p_id_participante
	 ORDER BY i.id DESC
	 LIMIT 1
	 FOR UPDATE;

	IF NOT FOUND THEN
		RAISE EXCEPTION 'No existe inscripcion para participante % en taller %', p_id_participante, p_id_taller;
	END IF;

	IF v_estado_actual = 'cancelado' THEN
		RAISE EXCEPTION 'La inscripcion % ya esta cancelada', v_id_inscripcion;
	ELSIF v_estado_actual NOT IN ('activo', 'pendiente') THEN
		RAISE EXCEPTION 'No se puede cancelar inscripcion % en estado %', v_id_inscripcion, v_estado_actual;
	END IF;

	UPDATE talleres.inscripciones i
	   SET estado = 'cancelado'
	 WHERE i.id = v_id_inscripcion;
END;
$$;


CREATE OR REPLACE FUNCTION talleres.trg_inscripciones_before_validar()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
	v_cupos_restantes INTEGER;
BEGIN
	IF NEW.estado NOT IN ('pendiente', 'activo', 'cancelado', 'finalizado') THEN
		RAISE EXCEPTION 'Estado invalido: %', NEW.estado;
	END IF;

	IF TG_OP = 'INSERT' THEN
		IF NEW.estado = 'activo' THEN
			v_cupos_restantes := talleres.fn_cupos_restantes(NEW.taller_id);
			IF v_cupos_restantes <= 0 THEN
				RAISE EXCEPTION 'Sin cupos para el taller %', NEW.taller_id;
			END IF;
		END IF;

		IF EXISTS (
			SELECT 1
			  FROM talleres.inscripciones i
			 WHERE i.taller_id = NEW.taller_id
			   AND i.participante_id = NEW.participante_id
			   AND i.estado IN ('activo', 'pendiente')
		) THEN
			RAISE EXCEPTION 'Ya existe una inscripcion activa o pendiente para participante % en taller %', NEW.participante_id, NEW.taller_id;
		END IF;
	END IF;

	IF TG_OP = 'UPDATE' THEN
		IF OLD.estado = NEW.estado THEN
			RETURN NEW;
		END IF;

		IF OLD.estado = 'cancelado' AND NEW.estado <> 'cancelado' THEN
			RAISE EXCEPTION 'No se permite reactivar desde CANCELADA por UPDATE directo; use el procedimiento de negocio';
		END IF;

		IF OLD.estado = 'pendiente' AND NEW.estado NOT IN ('activo', 'cancelado') THEN
			RAISE EXCEPTION 'Transicion invalida de PENDIENTE a %', NEW.estado;
		END IF;

		IF OLD.estado = 'activo' AND NEW.estado NOT IN ('cancelado', 'finalizado') THEN
			RAISE EXCEPTION 'Transicion invalida de ACTIVA a %', NEW.estado;
		END IF;

		IF OLD.estado = 'finalizado' AND NEW.estado <> 'finalizado' THEN
			RAISE EXCEPTION 'No se permite cambiar una inscripcion finalizada';
		END IF;

		IF NEW.estado = 'activo' THEN
			v_cupos_restantes := talleres.fn_cupos_restantes(NEW.taller_id);
			IF v_cupos_restantes <= 0 THEN
				RAISE EXCEPTION 'Sin cupos para activar en taller %', NEW.taller_id;
			END IF;
		END IF;
	END IF;

	RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_inscripciones_before_validar ON talleres.inscripciones;

CREATE TRIGGER trg_inscripciones_before_validar
BEFORE INSERT OR UPDATE ON talleres.inscripciones
FOR EACH ROW
EXECUTE FUNCTION talleres.trg_inscripciones_before_validar();


CREATE OR REPLACE FUNCTION talleres.trg_inscripciones_after_historial()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
	IF TG_OP = 'INSERT' THEN
		INSERT INTO talleres.historial (
			inscripciones_id,
			operacion,
			fecha,
			estado_anterior,
			estado_nuevo
		)
		VALUES (
			NEW.id,
			'ALTA',
			CURRENT_TIMESTAMP,
			NULL,
			NEW.estado
		);
	ELSIF TG_OP = 'UPDATE' AND NEW.estado IS DISTINCT FROM OLD.estado THEN
		INSERT INTO talleres.historial (
			inscripciones_id,
			operacion,
			fecha,
			estado_anterior,
			estado_nuevo
		)
		VALUES (
			NEW.id,
			'CAMBIO_ESTADO',
			CURRENT_TIMESTAMP,
			OLD.estado,
			NEW.estado
		);
	END IF;

	RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_inscripciones_after_historial ON talleres.inscripciones;

CREATE TRIGGER trg_inscripciones_after_historial
AFTER INSERT OR UPDATE ON talleres.inscripciones
FOR EACH ROW
EXECUTE FUNCTION talleres.trg_inscripciones_after_historial();


-- =====================================================================
-- 6. ROLES, USERS AND PRIVILEGES (unidad3.sql)
-- Replace CHANGE_ME with real passwords before running.
-- =====================================================================
DO $$
BEGIN
	IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'administrador') THEN
		CREATE ROLE administrador;
	END IF;
	IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'operador') THEN
		CREATE ROLE operador;
	END IF;
	IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'consultor') THEN
		CREATE ROLE consultor;
	END IF;
	IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'user_admin') THEN
		CREATE USER user_admin WITH PASSWORD 'CHANGE_ME';
	END IF;
	IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'user_operador') THEN
		CREATE USER user_operador WITH PASSWORD 'CHANGE_ME';
	END IF;
	IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'user_consultor') THEN
		CREATE USER user_consultor WITH PASSWORD 'CHANGE_ME';
	END IF;
END
$$;

GRANT USAGE, CREATE ON SCHEMA talleres TO administrador;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA talleres TO administrador;

GRANT USAGE ON SCHEMA talleres TO operador;
GRANT SELECT, INSERT, UPDATE
ON talleres.historial,
   talleres.inscripciones,
   talleres.talleres,
   talleres.participantes
TO operador;

GRANT USAGE ON SCHEMA talleres TO consultor;
GRANT SELECT ON talleres.v_inscripciones_activas TO consultor;

GRANT administrador TO user_admin;
GRANT operador TO user_operador;
GRANT consultor TO user_consultor;

REVOKE CREATE ON SCHEMA talleres FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA talleres FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA talleres FROM PUBLIC;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA talleres FROM PUBLIC;

ALTER DEFAULT PRIVILEGES IN SCHEMA talleres
REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

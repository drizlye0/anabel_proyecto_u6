-- Logica de negocio para cupos e inscripciones en esquema talleres (PostgreSQL)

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




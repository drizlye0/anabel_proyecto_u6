ALTER TABLE talleres.historial ALTER COLUMN estado_anterior DROP NOT NULL;

-- 7.1 Funcion de cupos restantes
-- Esperado: devuelve un entero >= 0
SELECT talleres.fn_cupos_restantes(1);

-- 7.2 Procedimiento de inscripcion
-- Esperado: inserta o reactiva inscripcion y registra ALTA/CAMBIO_ESTADO en historial
BEGIN;
	CALL talleres.sp_registrar_inscripcion(1, 4);

	SELECT i.id, i.taller_id, i.participante_id, i.estado, i.fecha_inscripcion
	FROM talleres.inscripciones i
	WHERE i.taller_id = 1
	  AND i.participante_id = 4 
	ORDER BY i.id DESC
	LIMIT 1;
ROLLBACK;

-- 7.3 Procedimiento de cancelacion
-- Esperado: estado pasa a 'cancelado'; si ya estaba cancelado debe fallar
BEGIN;
	CALL talleres.sp_cancelar_inscripcion(1, 1);

	SELECT i.id, i.estado
	FROM talleres.inscripciones i
	WHERE i.taller_id = 3
	  AND i.participante_id = 1
	ORDER BY i.id DESC
	LIMIT 1;
ROLLBACK;


-- 7.4 Trigger BEFORE
-- Caso A (estado invalido): debe fallar por validacion BEFORE
BEGIN;
	INSERT INTO talleres.inscripciones (taller_id, participante_id, fecha_inscripcion, estado)
	VALUES (3, 1, CURRENT_TIMESTAMP, 'estado_invalido');
ROLLBACK;

-- Caso B (transicion invalida): debe fallar de 'cancelado' a 'activo' por UPDATE directo
BEGIN;
	UPDATE talleres.inscripciones i
	   SET estado = 'activo'
	 WHERE i.id = (
		 SELECT i2.id
		 FROM talleres.inscripciones i2
		 WHERE i2.taller_id = 3 
		   AND i2.participante_id = 1
		   AND i2.estado = 'cancelado'
		 ORDER BY i2.id DESC
		 LIMIT 1
	 );
ROLLBACK;


-- 7.5 Trigger AFTER e historial
-- Esperado: inserta fila en historial al alta y al cambio de estado
BEGIN;
	CALL talleres.sp_registrar_inscripcion(1, 4);

	SELECT h.id, h.inscripciones_id, h.operacion, h.fecha, h.estado_anterior, h.estado_nuevo
	FROM talleres.historial h
	WHERE h.inscripciones_id = (
		SELECT i.id
		FROM talleres.inscripciones i
		WHERE i.taller_id = 1
		  AND i.participante_id = 4
		ORDER BY i.id DESC
		LIMIT 1
	)
	ORDER BY h.id DESC
	LIMIT 5;

	CALL talleres.sp_cancelar_inscripcion(1, 4);

	SELECT h.id, h.inscripciones_id, h.operacion, h.fecha, h.estado_anterior, h.estado_nuevo
	FROM talleres.historial h
	WHERE h.inscripciones_id = (
		SELECT i.id
		FROM talleres.inscripciones i
		WHERE i.taller_id = 1
		  AND i.participante_id = 4
		ORDER BY i.id DESC
		LIMIT 1
	)
	ORDER BY h.id DESC
	LIMIT 10;
ROLLBACK;
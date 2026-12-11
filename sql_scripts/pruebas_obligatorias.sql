-- =====================================================================
-- 1. Restriccion invalida
-- Esperado: ERROR, la fila se rechaza y los datos no cambian.
-- =====================================================================

-- 1. CHECK (cupo_maximo > 0): ERROR violates check constraint
BEGIN;
	INSERT INTO talleres.talleres (id, nombre, cupo_maximo)
	VALUES (999999, 'Taller invalido', 0);
ROLLBACK;


-- =====================================================================
-- 2. Consultas y vista
-- Esperado: la vista coincide con el conteo directo sobre la tabla.
-- =====================================================================
SELECT * FROM talleres.v_inscripciones_activas;

SELECT COUNT(*) AS activas_en_vista
FROM talleres.v_inscripciones_activas;

SELECT COUNT(*) AS activas_en_tabla
FROM talleres.inscripciones
WHERE estado = 'activo';


-- =====================================================================
-- 3. Acceso permitido y denegado
-- Ejecutar cada bloque conectado con el usuario indicado.
-- =====================================================================

-- user_operador: permitido
SELECT * FROM talleres.historial LIMIT 1;
-- user_operador: denegado (esperado: permission denied for table historial)
DELETE FROM talleres.historial WHERE id = 1;

-- user_consultor: permitido
SELECT * FROM talleres.v_inscripciones_activas LIMIT 1;
-- user_consultor: denegado (esperado: permission denied for table historial)
SELECT * FROM talleres.historial LIMIT 1;

-- Verificacion de privilegios (administrador)
SELECT has_table_privilege('operador',  'talleres.historial', 'DELETE') AS operador_delete,   -- false
       has_table_privilege('operador',  'talleres.historial', 'SELECT') AS operador_select,   -- true
       has_table_privilege('consultor', 'talleres.historial', 'SELECT') AS consultor_historial, -- false
       has_table_privilege('consultor', 'talleres.v_inscripciones_activas', 'SELECT') AS consultor_vista; -- true


-- =====================================================================
-- 4. COMMIT y ROLLBACK
-- Esperado: COMMIT persiste, ROLLBACK revierte.
-- =====================================================================

-- 4.a ROLLBACK: la inscripcion NO persiste
BEGIN;
	CALL talleres.sp_registrar_inscripcion(1, 4);
ROLLBACK;

SELECT COUNT(*) AS tras_rollback   -- esperado: 0
FROM talleres.inscripciones
WHERE taller_id = 1 AND participante_id = 4;

-- 4.b COMMIT: la inscripcion persiste
BEGIN;
	CALL talleres.sp_registrar_inscripcion(1, 4);
COMMIT;

SELECT COUNT(*) AS tras_commit     -- esperado: 1
FROM talleres.inscripciones
WHERE taller_id = 1 AND participante_id = 4 AND estado = 'activo';

-- Limpieza: volver al estado inicial (la cancelacion queda auditada en historial)
CALL talleres.sp_cancelar_inscripcion(1, 4);


-- =====================================================================
-- 5. Dos sesiones: conflicto simultaneo
-- Requiere DOS conexiones. Ajustar el taller a uno con 1 solo cupo libre:
--   SELECT talleres.fn_cupos_restantes(1);
-- Esperado: sp_registrar_inscripcion bloquea el taller con FOR UPDATE, por lo
-- que solo se acepta una operacion; la otra falla con "No hay cupos disponibles".
-- =====================================================================

-- Sesion A
-- BEGIN;
--   CALL talleres.sp_registrar_inscripcion(1, 4);   -- toma el ultimo cupo
--   -- (NO hacer COMMIT todavia)

-- Sesion B (queda esperando el bloqueo de la fila del taller)
-- BEGIN;
--   CALL talleres.sp_registrar_inscripcion(1, 5);

-- Sesion A
-- COMMIT;

-- Sesion B (se desbloquea y falla)
-- ERROR: No hay cupos disponibles para el taller 1
-- ROLLBACK;

-- Verificacion (cualquier sesion): solo una inscripcion nueva y cupos = 0
-- SELECT talleres.fn_cupos_restantes(1);


-- =====================================================================
-- 6. Registrar inscripcion y repetir en condicion invalida
-- Esperado: alta valida; segundo intento rechazado.
-- =====================================================================
BEGIN;
	-- Alta valida
	CALL talleres.sp_registrar_inscripcion(1, 4);

	SELECT i.id, i.taller_id, i.participante_id, i.estado
	FROM talleres.inscripciones i
	WHERE i.taller_id = 1 AND i.participante_id = 4
	ORDER BY i.id DESC
	LIMIT 1;                                  -- estado = 'activo'
ROLLBACK;

BEGIN;
	CALL talleres.sp_registrar_inscripcion(1, 4);
	-- Repetir: ERROR "El participante 4 ya tiene una inscripcion activa en el taller 1"
	CALL talleres.sp_registrar_inscripcion(1, 4);
ROLLBACK;


-- =====================================================================
-- 7. Registrar cancelacion y verificar historial
-- Esperado: estado 'cancelado' y filas ALTA + CAMBIO_ESTADO en historial.
-- =====================================================================
BEGIN;
	CALL talleres.sp_registrar_inscripcion(1, 4);
	CALL talleres.sp_cancelar_inscripcion(1, 4);

	SELECT i.id, i.estado
	FROM talleres.inscripciones i
	WHERE i.taller_id = 1 AND i.participante_id = 4
	ORDER BY i.id DESC
	LIMIT 1;                                  -- estado = 'cancelado'

	SELECT h.operacion, h.estado_anterior, h.estado_nuevo
	FROM talleres.historial h
	WHERE h.inscripciones_id = (
		SELECT i.id
		FROM talleres.inscripciones i
		WHERE i.taller_id = 1 AND i.participante_id = 4
		ORDER BY i.id DESC
		LIMIT 1
	)
	ORDER BY h.id;
	-- ALTA          | NULL   | activo
	-- CAMBIO_ESTADO | activo | cancelado

	-- Cancelar de nuevo: ERROR "La inscripcion % ya esta cancelada"
	CALL talleres.sp_cancelar_inscripcion(1, 4);
ROLLBACK;


-- =====================================================================
-- 8. Ejecutar funcion de calculo
-- Esperado: cupos = cupo_maximo - inscripciones activas (minimo 0).
-- =====================================================================
SELECT t.id,
       t.cupo_maximo,
       COUNT(i.id) FILTER (WHERE i.estado = 'activo')                        AS activas,
       GREATEST(t.cupo_maximo - COUNT(i.id) FILTER (WHERE i.estado = 'activo'), 0) AS esperado,
       talleres.fn_cupos_restantes(t.id)                                      AS fn_resultado
FROM talleres.talleres t
LEFT JOIN talleres.inscripciones i ON i.taller_id = t.id
GROUP BY t.id, t.cupo_maximo
ORDER BY t.id;
-- esperado = fn_resultado en todas las filas

-- Taller inexistente: ERROR "No existe el taller 999999"
SELECT talleres.fn_cupos_restantes(999999);

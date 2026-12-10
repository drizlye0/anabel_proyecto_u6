-- Prueba valida (user_consultor)
SELECT * FROM talleres.v_inscripciones_activas LIMIT 1;

-- Prueba invalida (user_consultor)
SELECT * FROM talleres.historial LIMIT 1;
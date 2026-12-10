-- Prueba valida (user_operador)
SELECT * FROM talleres.historial LIMIT 1;

-- Prueba invalida (user_operador)
DELETE FROM talleres.historial WHERE id = 1;
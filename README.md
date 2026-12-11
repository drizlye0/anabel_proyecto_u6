# Talleres CLI

Menú de línea de comandos (`menu_talleres.py`) para gestionar inscripciones a talleres en el esquema `talleres` de PostgreSQL. Usa [psycopg](https://www.psycopg.org/psycopg3/) 3, consultas parametrizadas, procedimientos almacenados (`CALL`), una vista, manejo de commit/rollback y siempre cierra la conexión.

El menú y los mensajes están en español; el código está en inglés.

## Requisitos

- Python 3.10+
- Una base de datos PostgreSQL con el esquema `talleres` cargado. Para crearlo, ejecute `script.sql` (cambie antes `CHANGE_ME` por las contraseñas reales de los usuarios):

  ```bash
  psql -h HOST -U USER -d DATABASE -f script.sql
  ```

## Instalación

```bash
# 1. Crear y activar el entorno virtual
python3 -m venv .venv
source .venv/bin/activate

# 2. Instalar dependencias (psycopg[binary], python-dotenv)
pip install -r requirements.txt

# 3. Configurar la conexión
cp .env.example .env
```

Edite `.env` con sus valores reales:

| Variable      | Descripción                        | Valor por defecto (marcador) |
|---------------|------------------------------------|------------------------------|
| `DB_HOST`     | Host de la base de datos           | `HOST`                       |
| `DB_PORT`     | Puerto de la base de datos         | `5432`                       |
| `DB_NAME`     | Nombre de la base de datos         | `DATABASE`                   |
| `DB_USER`     | Usuario de la base de datos        | `USER`                       |
| `DB_PASSWORD` | Contraseña de la base de datos     | `PASSWORD`                   |
| `DB_SSLMODE`  | Modo SSL (Neon requiere `require`) | `require`                    |

`.env` está en `.gitignore`; nunca lo suba al repositorio. Las variables de entorno reales tienen prioridad sobre el archivo.

## Ejecución

```bash
.venv/bin/python menu_talleres.py
```

## Menú

```
-- MENU --
1. Consultar talleres con cupo
2. Registrar inscripción
3. Registrar cancelación
4. Consultar inscripciones activas
5. Salir
Seleccione:
```

| Opción | Acción | Objeto de base de datos |
|--------|--------|-------------------------|
| 1 | Lista los talleres con cupo disponible | `talleres.talleres` + `talleres.fn_cupos_restantes(id)` |
| 2 | Pide el ID del taller y del participante y registra la inscripción | `CALL talleres.sp_registrar_inscripcion(%s, %s)` |
| 3 | Pide el ID del taller y del participante y cancela la inscripción | `CALL talleres.sp_cancelar_inscripcion(%s, %s)` |
| 4 | Lista las inscripciones activas | vista `talleres.v_inscripciones_activas` |
| 5 | Cierra la conexión y sale | - |

## Comportamiento

- **Parámetros:** todos los valores se pasan como parámetros `%s`; nunca se concatenan en el SQL.
- **Transacciones:** `commit()` tras cada operación exitosa; `rollback()` cuando se lanza un `psycopg.Error`.
- **Errores:** los errores de base de datos (taller sin cupo, inscripción duplicada, transición de estado inválida, taller inexistente, etc.) muestran el mensaje del servidor y regresan al menú. Los IDs no numéricos se rechazan antes de ejecutar cualquier consulta.
- **Conexión:** se abre una vez al iniciar y se cierra en un bloque `finally`, incluso con Ctrl+C.

## Archivos del proyecto

| Ruta | Propósito |
|------|-----------|
| `menu_talleres.py` | Menú CLI |
| `requirements.txt` | Dependencias de Python |
| `.env.example` | Plantilla de conexión |
| `script.sql` | Script maestro: esquema, tablas, vista, datos, funciones, triggers, roles y privilegios |
| `sql_scripts/` | Scripts originales por unidad y scripts de prueba |

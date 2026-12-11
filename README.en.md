# Talleres CLI

Command-line menu (`menu_talleres.py`) for managing workshop enrollments in the PostgreSQL `talleres` schema. It uses [psycopg](https://www.psycopg.org/psycopg3/) 3, parameterized queries, stored procedures (`CALL`), a view, commit/rollback handling and always closes the connection.

The menu and messages are in Spanish; the code is in English.

## Requirements

- Python 3.10+
- A PostgreSQL database with the `talleres` schema loaded (see `sql_scripts/`)

## Setup

```bash
# 1. Create and activate the virtual environment
python3 -m venv .venv
source .venv/bin/activate

# 2. Install dependencies (psycopg[binary], python-dotenv)
pip install -r requirements.txt

# 3. Configure the connection
cp .env.example .env
```

Edit `.env` with your real values:

| Variable      | Description               | Default (placeholder) |
|---------------|---------------------------|-----------------------|
| `DB_HOST`     | Database host             | `HOST`                |
| `DB_PORT`     | Database port             | `5432`                |
| `DB_NAME`     | Database name             | `DATABASE`            |
| `DB_USER`     | Database user             | `USER`                |
| `DB_PASSWORD` | Database password         | `PASSWORD`            |
| `DB_SSLMODE`  | SSL mode (Neon needs `require`) | `require`       |

`.env` is listed in `.gitignore`; never commit it. Real environment variables take precedence over the file.

## Run

```bash
.venv/bin/python menu_talleres.py
```

## Menu

```
-- MENU --
1. Consultar talleres con cupo
2. Registrar inscripción
3. Registrar cancelación
4. Consultar inscripciones activas
5. Salir
Seleccione:
```

| Option | Action | Database object used |
|--------|--------|----------------------|
| 1 | Lists workshops with remaining capacity | `talleres.talleres` + `talleres.fn_cupos_restantes(id)` |
| 2 | Asks for workshop and participant IDs and enrolls | `CALL talleres.sp_registrar_inscripcion(%s, %s)` |
| 3 | Asks for workshop and participant IDs and cancels | `CALL talleres.sp_cancelar_inscripcion(%s, %s)` |
| 4 | Lists active enrollments | view `talleres.v_inscripciones_activas` |
| 5 | Closes the connection and exits | - |

## Behavior

- **Parameters:** all values are passed as `%s` parameters, never concatenated into SQL.
- **Transactions:** `commit()` after each successful operation; `rollback()` when a `psycopg.Error` is raised.
- **Errors:** database errors (full capacity, duplicate enrollment, invalid state transition, missing workshop, etc.) print the server message and return to the menu. Non-numeric IDs are rejected before any query.
- **Connection:** opened once at startup and closed in a `finally` block, including on Ctrl+C.

## Project files

| Path | Purpose |
|------|---------|
| `menu_talleres.py` | CLI menu |
| `requirements.txt` | Python dependencies |
| `.env.example` | Connection template |
| `sql_scripts/` | Schema logic, roles and test scripts |

import os

import psycopg
from dotenv import load_dotenv

# Reads variables from a local .env file (see .env.example); real env vars win.
load_dotenv()

# Placeholders are used when a variable is missing.
DB_CONFIG = {
    "host": os.getenv("DB_HOST", "HOST"),
    "port": int(os.getenv("DB_PORT", "5432")),
    "dbname": os.getenv("DB_NAME", "DATABASE"),
    "user": os.getenv("DB_USER", "USER"),
    "password": os.getenv("DB_PASSWORD", "PASSWORD"),
    "sslmode": os.getenv("DB_SSLMODE", "require"),
}

MENU = """
-- MENU --
1. Consultar talleres con cupo
2. Registrar inscripción
3. Registrar cancelación
4. Consultar inscripciones activas
5. Salir
"""


def read_int(prompt):
    """Ask for an integer; return None if the input is not a valid number."""
    value = input(prompt).strip()
    if not value.lstrip("-").isdigit():
        print("Error: debe ingresar un número entero.")
        return None
    return int(value)


def print_table(columns, rows):
    if not rows:
        print("Sin resultados.")
        return
    widths = [
        max(len(str(col)), *(len(str(row[i])) for row in rows))
        for i, col in enumerate(columns)
    ]
    print(" | ".join(str(col).ljust(widths[i]) for i, col in enumerate(columns)))
    print("-+-".join("-" * w for w in widths))
    for row in rows:
        print(" | ".join(str(value).ljust(widths[i]) for i, value in enumerate(row)))


def list_workshops_with_capacity(conn):
    query = """
        SELECT t.id, t.nombre, t.cupo_maximo,
               talleres.fn_cupos_restantes(t.id) AS cupos_restantes
          FROM talleres.talleres t
         WHERE talleres.fn_cupos_restantes(t.id) > %s
         ORDER BY t.id
    """
    with conn.cursor() as cur:
        cur.execute(query, (0,))
        columns = [d.name for d in cur.description]
        print_table(columns, cur.fetchall())
    conn.commit()


def register_enrollment(conn):
    workshop_id = read_int("ID del taller: ")
    participant_id = read_int("ID del participante: ")
    if workshop_id is None or participant_id is None:
        return
    with conn.cursor() as cur:
        cur.execute(
            "CALL talleres.sp_registrar_inscripcion(%s, %s)",
            (workshop_id, participant_id),
        )
    conn.commit()
    print("Inscripción registrada correctamente.")


def register_cancellation(conn):
    workshop_id = read_int("ID del taller: ")
    participant_id = read_int("ID del participante: ")
    if workshop_id is None or participant_id is None:
        return
    with conn.cursor() as cur:
        cur.execute(
            "CALL talleres.sp_cancelar_inscripcion(%s, %s)",
            (workshop_id, participant_id),
        )
    conn.commit()
    print("Cancelación registrada correctamente.")


def list_active_enrollments(conn):
    with conn.cursor() as cur:
        cur.execute("SELECT * FROM talleres.v_inscripciones_activas")
        columns = [d.name for d in cur.description]
        print_table(columns, cur.fetchall())
    conn.commit()


ACTIONS = {
    "1": list_workshops_with_capacity,
    "2": register_enrollment,
    "3": register_cancellation,
    "4": list_active_enrollments,
}


def main():
    conn = None
    try:
        conn = psycopg.connect(**DB_CONFIG)
        while True:
            print(MENU)
            option = input("Seleccione: ").strip()
            if option == "5":
                print("Saliendo...")
                break
            action = ACTIONS.get(option)
            if action is None:
                print("Opción inválida. Seleccione un número del 1 al 5.")
                continue
            try:
                action(conn)
            except psycopg.Error as exc:
                conn.rollback()
                message = exc.diag.message_primary or str(exc)
                print(f"Error de base de datos: {message}")
    except psycopg.OperationalError as exc:
        print(f"No se pudo conectar a la base de datos: {exc}")
    except (KeyboardInterrupt, EOFError):
        print("\nPrograma interrumpido por el usuario.")
    finally:
        if conn is not None and not conn.closed:
            conn.rollback()
            conn.close()
            print("Conexión cerrada.")


if __name__ == "__main__":
    main()

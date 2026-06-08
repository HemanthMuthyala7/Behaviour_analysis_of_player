import datetime
import os
from decimal import Decimal
from pathlib import Path

import mysql.connector
from dotenv import load_dotenv
from flask import Flask, jsonify, request
from flask_cors import CORS

BACKEND_DIR = Path(__file__).resolve().parent
ROOT_DIR = BACKEND_DIR.parent

# Load DB_* from project root first, then backend/.env (overrides for local dev).
load_dotenv(ROOT_DIR / ".env")
load_dotenv(BACKEND_DIR / ".env", override=True)

app = Flask(__name__)
CORS(app)


@app.after_request
def disable_api_caching(response):
    if request.path.startswith("/api/"):
        response.headers["Cache-Control"] = "no-store, no-cache, must-revalidate, max-age=0"
        response.headers["Pragma"] = "no-cache"
    return response


DB_CONFIG = {
    "host": os.getenv("DB_HOST", "localhost"),
    "port": int(os.getenv("DB_PORT", "3306")),
    "user": os.getenv("DB_USER", "root"),
    "password": os.getenv("DB_PASSWORD", ""),
    "database": os.getenv("DB_NAME", "dbms_1"),
}

CORE_TABLES = [
    "players",
    "global_benchmark",
    "matches",
    "behaviour",
    "behaviour_report",
    "reports",
    "reviews",
    "penalty",
]

MAIN_SQL_SCRIPTS = [
    {"file": "schema.sql", "title": "Schema Creation"},
    {"file": "seed.sql", "title": "Seed Data"},
    {"file": "check_results.sql", "title": "Check Results"},
    {"file": "normalization_reports.sql", "title": "Normalization Reports"},
    {"file": "unit5_transactions_concurrency.sql", "title": "Unit 5 Transactions"},
    {"file": "locking.sql", "title": "Locking Demo"},
]


def normalize_datetime(value):
    if value is None:
        return None
    value = str(value).strip()
    if not value:
        return None
    # If only date is provided, store as midnight in DATETIME column.
    if len(value) == 10 and value.count("-") == 2:
        return f"{value} 00:00:00"
    # Browser datetime-local inputs contain "T", MySQL DATETIME expects a space.
    return value.replace("T", " ")


def to_int_or_none(value):
    if value is None or value == "":
        return None
    return int(value)


def to_float_or_none(value):
    if value is None or value == "":
        return None
    return float(value)


def get_connection(include_database=True):
    config = DB_CONFIG.copy()
    if not include_database:
        config.pop("database", None)
    return mysql.connector.connect(**config)


def json_safe_cell(value):
    """Values MySQL returns (Decimal, date, bytes) are not always JSON-safe for Flask/jsonify."""
    if value is None:
        return None
    if isinstance(value, Decimal):
        return float(value)
    if isinstance(value, datetime.datetime):
        return value.strftime("%Y-%m-%d %H:%M:%S")
    if isinstance(value, datetime.date):
        return value.isoformat()
    if isinstance(value, (bytes, bytearray)):
        return value.decode("utf-8", errors="replace")
    if isinstance(value, (str, int, float, bool)):
        return value
    return str(value)


def json_safe_row(row):
    return [json_safe_cell(v) for v in row]


def result_column_names(description):
    names = []
    for i, col in enumerate(description):
        n = col[0]
        if n is None or (isinstance(n, str) and n.strip() == ""):
            names.append(f"col_{i}")
        else:
            names.append(n)
    return names


def rows_to_dicts(cursor):
    columns = result_column_names(cursor.description)
    return [dict(zip(columns, json_safe_row(row))) for row in cursor.fetchall()]


def split_sql_script(script_text):
    statements = []
    delimiter = ";"
    buffer = []

    for raw_line in script_text.splitlines():
        line = raw_line.rstrip()
        stripped = line.strip()

        # Ignore standalone comment lines.
        if stripped.startswith("--"):
            continue

        upper = stripped.upper()
        if upper.startswith("DELIMITER "):
            delimiter = stripped.split(None, 1)[1]
            continue

        buffer.append(line)
        chunk = "\n".join(buffer).rstrip()
        if delimiter and chunk.endswith(delimiter):
            statement = chunk[: -len(delimiter)].strip()
            if statement:
                statements.append(statement)
            buffer = []

    tail = "\n".join(buffer).strip()
    if tail:
        statements.append(tail)

    return statements


def execute_sql_file(file_name):
    sql_path = ROOT_DIR / file_name
    script = sql_path.read_text(encoding="utf-8")
    connection = get_connection(include_database=False if file_name == "schema.sql" else True)
    execution_steps = []
    try:
        # Buffered cursor ensures full result sets are fetched (avoids empty client-side reads).
        cursor = connection.cursor(buffered=True)
        statements = split_sql_script(script)
        for statement in statements:
            cursor.execute(statement)
            # Drain current and all subsequent result sets to avoid
            # "Commands out of sync" on statements like CALL procedures.
            while True:
                if cursor.with_rows:
                    columns = result_column_names(cursor.description)
                    rows = cursor.fetchall()
                    execution_steps.append(
                        {
                            "type": "result_set",
                            "columns": columns,
                            "rows": [json_safe_row(row) for row in rows],
                            "row_count": len(rows),
                        }
                    )

                has_next = cursor.nextset()
                if not has_next:
                    break
        connection.commit()
        return {
            "script": file_name,
            "status": "success",
            "steps": execution_steps,
        }
    finally:
        connection.close()


@app.get("/api/health")
def health():
    return jsonify({"ok": True})


@app.post("/api/setup")
def setup_database():
    try:
        schema_result = execute_sql_file("schema.sql")
        seed_result = execute_sql_file("seed.sql")
        return jsonify(
            {
                "message": "Database schema and seed completed successfully.",
                "executions": [schema_result, seed_result],
            }
        )
    except Exception as exc:
        return jsonify({"error": str(exc)}), 500


@app.get("/api/scripts")
def scripts():
    return jsonify({"scripts": MAIN_SQL_SCRIPTS})


@app.post("/api/execute-script")
def execute_script():
    body = request.get_json(silent=True) or {}
    script_name = body.get("script")
    valid_files = {item["file"] for item in MAIN_SQL_SCRIPTS}

    if script_name not in valid_files:
        return jsonify({"error": "Invalid script requested."}), 400

    try:
        execution = execute_sql_file(script_name)
        return jsonify(execution)
    except Exception as exc:
        return jsonify({"error": str(exc), "script": script_name}), 500


@app.get("/api/reference-data")
def reference_data():
    try:
        connection = get_connection()
        cursor = connection.cursor()

        cursor.execute("SELECT player_id, player_name, rank_tier, status FROM players ORDER BY player_id")
        players = rows_to_dicts(cursor)

        cursor.execute("SELECT match_id, match_type, date_played FROM matches ORDER BY match_id")
        matches = rows_to_dicts(cursor)

        cursor.execute("SELECT match_type FROM global_benchmark ORDER BY match_type")
        match_types = [row["match_type"] for row in rows_to_dicts(cursor)]

        connection.close()
        return jsonify(
            {
                "players": players,
                "matches": matches,
                "match_types": match_types,
            }
        )
    except Exception as exc:
        return jsonify({"error": str(exc)}), 500


@app.get("/api/tables")
def get_tables():
    try:
        connection = get_connection()
        cursor = connection.cursor()
        payload = {}

        for table_name in CORE_TABLES:
            cursor.execute(f"SELECT * FROM {table_name}")
            payload[table_name] = rows_to_dicts(cursor)

        connection.close()
        return jsonify(payload)
    except Exception as exc:
        return jsonify({"error": str(exc)}), 500


@app.post("/api/player-flow")
def create_player_flow():
    body = request.get_json(silent=True) or {}
    player_mode = body.get("playerMode", "new")
    match_mode = body.get("matchMode", "new")
    player = body.get("player", {})
    match_data = body.get("match", {})
    behaviour = body.get("behaviour", {})

    connection = None
    try:
        connection = get_connection()
        cursor = connection.cursor()
        connection.start_transaction()

        # Resolve player_id from either an existing player or a newly inserted player.
        if player_mode == "existing":
            player_id = int(player.get("player_id"))
        else:
            cursor.execute(
                """
                INSERT INTO players (player_name, rank_tier, level, account_created_date, status)
                VALUES (%s, %s, %s, %s, %s)
                """,
                (
                    player.get("player_name"),
                    player.get("rank_tier"),
                    to_int_or_none(player.get("level")),
                    player.get("account_created_date"),
                    player.get("status", "Legit"),
                ),
            )
            player_id = cursor.lastrowid

        # Resolve match_id from either an existing match or a newly inserted match.
        if match_mode == "existing":
            match_id = int(match_data.get("match_id"))
        else:
            cursor.execute(
                """
                INSERT INTO matches (match_type, date_played)
                VALUES (%s, %s)
                """,
                (
                    match_data.get("match_type"),
                    normalize_datetime(match_data.get("date_played")),
                ),
            )
            match_id = cursor.lastrowid

        cursor.execute(
            """
            INSERT INTO behaviour (
                player_id,
                match_id,
                kills,
                headshots,
                speed,
                reaction_time,
                ping,
                accuracy
            )
            VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
            """,
            (
                player_id,
                match_id,
                to_int_or_none(behaviour.get("kills")),
                to_int_or_none(behaviour.get("headshots")),
                to_float_or_none(behaviour.get("speed")),
                to_float_or_none(behaviour.get("reaction_time")),
                to_int_or_none(behaviour.get("ping")),
                to_float_or_none(behaviour.get("accuracy")),
            ),
        )

        # Trigger on behaviour insert automatically updates:
        # behaviour_report, reports, reviews, players status, penalty.
        connection.commit()
        return jsonify(
            {
                "message": "Player flow recorded successfully.",
                "player_id": player_id,
                "match_id": match_id,
            }
        )
    except Exception as exc:
        if connection:
            connection.rollback()
        return jsonify({"error": str(exc)}), 400
    finally:
        if connection:
            connection.close()


@app.post("/api/delete-player")
def delete_player():
    body = request.get_json(silent=True) or {}
    raw_id = body.get("player_id")
    if raw_id is None or raw_id == "":
        player_id = None
    else:
        player_id = to_int_or_none(str(raw_id).strip())
    player_name = (body.get("player_name") or "").strip()

    if player_id is None and not player_name:
        return jsonify({"error": "Provide player_id or player_name."}), 400

    connection = None
    cursor = None
    try:
        connection = get_connection()
        cursor = connection.cursor()
        connection.start_transaction()
        cursor.execute("SET FOREIGN_KEY_CHECKS = 0")

        if player_id is not None:
            cursor.execute("SELECT player_id FROM players WHERE player_id = %s", (player_id,))
        else:
            cursor.execute(
                "SELECT player_id FROM players WHERE LOWER(TRIM(player_name)) = LOWER(TRIM(%s))",
                (player_name,),
            )

        player_ids = [row[0] for row in cursor.fetchall()]
        if not player_ids:
            connection.rollback()
            return jsonify({"error": "No matching player found."}), 404

        placeholders = ", ".join(["%s"] * len(player_ids))
        params = tuple(player_ids)

        cursor.execute(f"DELETE FROM penalty WHERE player_id IN ({placeholders})", params)
        cursor.execute(f"DELETE FROM reviews WHERE player_id IN ({placeholders})", params)
        cursor.execute(f"DELETE FROM reports WHERE player_id IN ({placeholders})", params)
        cursor.execute(f"DELETE FROM behaviour_report WHERE player_id IN ({placeholders})", params)
        cursor.execute(f"DELETE FROM behaviour WHERE player_id IN ({placeholders})", params)
        cursor.execute(f"DELETE FROM players WHERE player_id IN ({placeholders})", params)

        cursor.execute(f"SELECT COUNT(*) FROM players WHERE player_id IN ({placeholders})", params)
        still_there = cursor.fetchone()[0]
        if still_there:
            connection.rollback()
            return jsonify({"error": "Delete did not remove all player rows; rolled back."}), 500

        connection.commit()

        return jsonify(
            {
                "message": "Player records deleted successfully.",
                "deleted_player_ids": player_ids,
                "deleted_count": len(player_ids),
            }
        )
    except Exception as exc:
        if connection:
            connection.rollback()
        return jsonify({"error": str(exc)}), 400
    finally:
        if cursor:
            try:
                cursor.execute("SET FOREIGN_KEY_CHECKS = 1")
            except Exception:
                pass
        if connection:
            connection.close()


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=True)

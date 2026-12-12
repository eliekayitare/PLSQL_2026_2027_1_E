import os
import getpass
from flask import Flask, jsonify, request, render_template

import actions
from ask_engine import AskEngine, SUGGESTIONS


def overview(backend):
    sel = backend.select
    flagged = [r[0] for r in sel("SELECT circuit_name FROM v_ai_circuit_status WHERE risk_status = 'HIGH_RISK' ORDER BY circuit_name")[1]]
    circuits_total = sel("SELECT COUNT(*) FROM v_ai_circuit_status")[1][0][0]
    approved = sel("SELECT COUNT(*) FROM v_ai_circuit_status WHERE certification_status = 'APPROVED'")[1][0][0]
    suspended = sel("SELECT COUNT(*) FROM v_ai_circuit_status WHERE certification_status = 'SUSPENDED'")[1][0][0]
    warnings_high = sel("SELECT COUNT(*) FROM v_ai_warnings WHERE target_year = 2023 AND logistic_risk = 'HIGH'")[1][0][0]
    tower = sel("SELECT circuit_name, races_held, collisions, collision_rate_pct FROM v_ai_circuit_collisions "
                "WHERE races_held >= 5 ORDER BY collision_rate_pct DESC FETCH FIRST 10 ROWS ONLY")
    constructors = sel("SELECT constructor_name, SUM(entries) AS entries, SUM(mechanical_failures) AS failures, "
                       "ROUND(100 * SUM(mechanical_failures) / SUM(entries), 2) AS rate_pct FROM v_ai_constructor_failures "
                       "WHERE season_year BETWEEN 2018 AND 2022 GROUP BY constructor_name HAVING SUM(entries) >= 20 "
                       "ORDER BY rate_pct DESC FETCH FIRST 8 ROWS ONLY")
    era = sel("SELECT era, entries, dnfs, dnf_rate_pct, mechanical_rate_pct, collision_rate_pct FROM v_ai_era_dnf ORDER BY era")
    warnings = sel("SELECT constructor_name, circuit_name, target_round, ROUND(100 * logistic_probability, 1) AS logistic_pct, "
                   "ROUND(100 * moving_avg_probability, 1) AS moving_avg_pct FROM v_ai_warnings "
                   "WHERE target_year = 2023 AND logistic_risk = 'HIGH' ORDER BY logistic_probability DESC FETCH FIRST 10 ROWS ONLY")
    load = sel("SELECT source_file, rows_staged, rows_loaded, rows_rejected, rows_flagged FROM v_ai_load_summary ORDER BY source_file")

    def pack(result):
        return {"columns": result[0], "rows": result[1]}

    return {
        "strip": {"circuits": circuits_total, "flagged": len(flagged), "approved": approved,
                  "suspended": suspended, "warnings_high": warnings_high},
        "flagged": flagged,
        "tower": pack(tower),
        "constructors": pack(constructors),
        "era": pack(era),
        "warnings": pack(warnings),
        "load": pack(load),
    }


def create_app(backend):
    app = Flask(__name__)
    engine = AskEngine(backend)

    @app.get("/")
    def index():
        return render_template("index.html", suggestions=SUGGESTIONS)

    @app.get("/api/users")
    def users():
        return jsonify(backend.users())

    @app.get("/api/actions")
    def action_list():
        return jsonify(actions.ACTIONS)

    @app.get("/api/overview")
    def overview_data():
        return jsonify(overview(backend))

    @app.post("/api/action")
    def run_action():
        body = request.get_json(silent=True) or {}
        action = actions.BY_ID.get(body.get("action"))
        username = (body.get("username") or "").strip()
        if action is None:
            return jsonify({"lines": ["[ERROR] Unknown action."]}), 400
        if not username:
            return jsonify({"lines": ["[ERROR] Choose who you are acting as first."]}), 400
        try:
            args = actions.build_args(action, username, body.get("values") or {})
        except ValueError as e:
            return jsonify({"lines": ["[ERROR] " + str(e)]}), 400
        return jsonify({"lines": backend.call(action["id"], args)})

    @app.post("/api/ask")
    def ask():
        body = request.get_json(silent=True) or {}
        return jsonify(engine.ask(body.get("question")))

    return app


def ask_password(label, env_name):
    return os.environ.get(env_name) or getpass.getpass(label + " password: ")


if __name__ == "__main__":
    from db import OracleBackend
    backend = OracleBackend(ask_password("ai_reader", "FIA_AI_PASSWORD"), ask_password("fia_project", "FIA_APP_PASSWORD"))
    create_app(backend).run(host="127.0.0.1", port=5000, debug=False)

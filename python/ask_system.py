"""
ask_system.py - "Ask your system" (INSY 8311 Final Project, MUTIMURA Danny 29643)

A user types a question in normal words. A FREE LOCAL model (Ollama, qwen2.5:3b)
answers using ONLY the data in the project's views.

Safety design (why the AI can never change data or invent facts):
 1. The user's role is checked in PL/SQL first (agri_security_pkg.verify_access
    with action ASK_SYSTEM). Inactive / unauthorised users get the PL/SQL error.
 2. The model only sees the list of V_* views (from view V_AI_CATALOG) and their
    columns - never the tables.
 3. The model does NOT write free SQL for normal questions: it only picks one
    of the vetted question types below (QUESTION_TYPES) and the crop /
    district / year. Python maps those names onto the real values in the
    database and runs a fixed SELECT on a view with bind variables.
    Only for unusual questions ("other") the model writes ONE SELECT, which
    Python rejects unless it is a single SELECT/WITH that reads only allowed
    views and contains no DML/DDL/PLSQL keywords.
 4. The query runs inside  SET TRANSACTION READ ONLY  - Oracle itself refuses
    any INSERT/UPDATE/DELETE in that transaction (ORA-01456).
 5. The model writes the answer from the returned rows only; if there are no
    rows it must say the data is not available. The SQL and the rows are
    printed so the user can check the answer.

Usage:
    python python/ask_system.py --user 2 "Which district produced the most maize in 2025?"
    python python/ask_system.py --user 2            (interactive)
"""
import argparse
import difflib
import json
import re
import sys

import oracledb
import requests

from db_config import db_params
OLLAMA_URL = "http://localhost:11434/api/chat"
MODEL = "qwen2.5:3b"
MAX_ROWS = 40

FORBIDDEN = re.compile(
    r"\b(INSERT|UPDATE|DELETE|MERGE|DROP|ALTER|CREATE|GRANT|REVOKE|TRUNCATE|EXECUTE|EXEC|BEGIN|"
    r"DECLARE|CALL|COMMIT|ROLLBACK|LOCK|RENAME|DBMS_\w+|UTL_\w+|FOR\s+UPDATE)\b", re.I)

# requests to CHANGE data are refused before the model is even called
CHANGE_REQUEST = re.compile(
    r"^\W*(please\s+|can you\s+|could you\s+|kindly\s+)?(delete|remove|drop|erase|clear|update|change|modify|edit|"
    r"insert|add|create|register|record|close|approve|verify|reject|set|reset|truncate|grant|revoke)\b", re.I)

VIEW_NOTES = {
    "V_CROP_STATS": "one row per survey_year, season_code (A/B/C), district, crop: area (ha), yield_kg_ha, production_mt. NISR 2021-2025.",
    "V_Q1_TOP_CROPS_BY_DISTRICT": "yearly production (A+B+C) of each crop per district with crop_rank (1 = biggest).",
    "V_Q2_LOSS_BY_CROP": "NISR % of production lost after harvest, sold, stored, own consumption, per crop/season/year.",
    "V_Q2_DISTRICT_LOSS_RATES": "estimated post-harvest loss (MT and %) per district and year; loss_rank 1 = highest loss rate.",
    "V_Q3_FERTILIZER_VS_YIELD": "per district/crop/season: yield_kg_ha and % of farmers using inorganic / organic fertilizer.",
    "V_Q3_FERT_YIELD_CORRELATION": "per crop and season: correlation between inorganic fertilizer use and yield.",
    "V_Q4_PRODUCTION_USE": "per crop/season/year: production and MT sold, stored, lost, own consumption.",
    "V_Q4_USE_SUMMARY": "per year: national MT and % sold, stored, lost.",
    "V_Q5_LOWEST_YIELDS": "per year/season/crop/district: yield, national yield, yield_index (100 = national average), low_rank 1 = lowest.",
    "V_Q5_DISTRICT_YIELD_INDEX": "per year and district: average yield index over all crops; lowest_rank 1 = lowest yields.",
    "V_FORECASTS": "2026 production forecasts per district/crop/season: moving average vs linear trend, backtest errors, chosen method.",
    "V_ALERTS": "system alerts: LOSS_RATE (>20% loss), YIELD_DROP, FORECAST_DROP, with status and message.",
    "V_RECORDED_PRODUCTION": "farmer production records entered in the system (SIMULATED_DEMO) with sold/stored/lost kg and status.",
}


# --------------------------------------------------------------------------
# Vetted question types: the model picks one, Python runs the fixed SELECT.
# :crop / :district / :year are bind variables (never pasted into the SQL).
# --------------------------------------------------------------------------
QUESTION_TYPES = {
    "top_crops_in_district": ("biggest crops grown in ONE district (needs district)",
        "SELECT crop_name, annual_production_mt, crop_rank FROM v_q1_top_crops_by_district "
        "WHERE district_name = :district AND survey_year = :year ORDER BY crop_rank FETCH FIRST 5 ROWS ONLY"),
    "top_districts_for_crop": ("which districts produce the most of ONE crop (needs crop)",
        "SELECT district_name, annual_production_mt FROM v_q1_top_crops_by_district "
        "WHERE crop_name = :crop AND survey_year = :year ORDER BY annual_production_mt DESC FETCH FIRST 5 ROWS ONLY"),
    "production_trend": ("how production / yield of a crop changed over the years 2021-2025 (needs crop, district optional)",
        "SELECT survey_year, ROUND(SUM(production_mt)) AS production_mt, "
        "ROUND(SUM(production_mt) * 1000 / NULLIF(SUM(harvested_area_ha), 0)) AS yield_kg_ha "
        "FROM v_crop_stats WHERE crop_name = :crop AND (:district IS NULL OR district_name = :district) "
        "GROUP BY survey_year ORDER BY survey_year"),
    "highest_loss_districts": ("districts with the highest post-harvest loss rate",
        "SELECT district_name, est_loss_rate_pct, est_loss_mt, loss_rank FROM v_q2_district_loss_rates "
        "WHERE survey_year = :year ORDER BY loss_rank FETCH FIRST 5 ROWS ONLY"),
    "loss_by_crop": ("which crops lose the biggest % after harvest",
        "SELECT crop_name, ROUND(AVG(loss_pct), 2) AS loss_pct, ROUND(AVG(sold_pct), 1) AS sold_pct, "
        "ROUND(AVG(stored_pct), 1) AS stored_pct FROM v_q2_loss_by_crop WHERE survey_year = :year "
        "GROUP BY crop_name ORDER BY loss_pct DESC FETCH FIRST 8 ROWS ONLY"),
    "fertilizer_effect": ("does fertilizer use go with higher yields (crop optional)",
        "SELECT crop_name, season_code, corr_inorganic_yield, avg_yield_high_fert, avg_yield_low_fert, observations "
        "FROM v_q3_fert_yield_correlation WHERE (:crop IS NULL OR crop_name = :crop) "
        "ORDER BY corr_inorganic_yield DESC FETCH FIRST 8 ROWS ONLY"),
    "sold_stored_lost": ("national share of the harvest sold / stored / lost, per year",
        "SELECT survey_year, sold_share_pct, stored_share_pct, lost_share_pct, production_mt FROM v_q4_use_summary "
        "ORDER BY survey_year"),
    "crop_use": ("what happens to the harvest of ONE crop: sold / stored / lost / eaten (needs crop)",
        "SELECT survey_year, season_code, sold_pct, stored_pct, loss_pct, own_consumption_pct FROM v_q4_production_use "
        "WHERE crop_name = :crop AND survey_year = :year ORDER BY season_code"),
    "lowest_yield_districts": ("districts with the lowest yields overall (all crops)",
        "SELECT district_name, avg_yield_index, lowest_rank FROM v_q5_district_yield_index "
        "WHERE survey_year = :year ORDER BY lowest_rank FETCH FIRST 5 ROWS ONLY"),
    "lowest_yield_for_crop": ("districts with the lowest yield for ONE crop (needs crop)",
        "SELECT district_name, season_code, yield_kg_ha, national_yield_kg_ha, yield_index FROM v_q5_lowest_yields "
        "WHERE crop_name = :crop AND survey_year = :year ORDER BY yield_index FETCH FIRST 5 ROWS ONLY"),
    "forecast": ("predicted production for 2026, or expected drops (crop / district optional)",
        "SELECT district_name, crop_name, season_code, last_actual_mt, chosen_forecast_mt, chosen_method, change_pct "
        "FROM v_forecasts WHERE (:crop IS NULL OR crop_name = :crop) AND (:district IS NULL OR district_name = :district) "
        "ORDER BY change_pct FETCH FIRST 8 ROWS ONLY"),
    "open_alerts": ("current warnings / alerts (district optional)",
        "SELECT alert_type, severity, district_name, crop_name, message FROM v_alerts "
        "WHERE alert_status = 'OPEN' AND (:district IS NULL OR district_name = :district) "
        "ORDER BY alert_id DESC FETCH FIRST 8 ROWS ONLY"),
    "recorded_production": ("farmer production records entered in the system (demo records)",
        "SELECT production_id, farmer, district_name, crop_name, harvest_qty_kg, sold_kg, lost_kg, loss_rate_pct, "
        "production_status FROM v_recorded_production ORDER BY production_id"),
}
DATA_YEARS = range(2021, 2026)
# everyday words that name a crop group -> the main NISR crop of that group
GENERIC_CROPS = {"BEAN": "Bush bean", "BEANS": "Bush bean", "POTATO": "Irish potato", "POTATOES": "Irish potato",
                 "RICE": "Paddy rice", "BANANA": "Cooking banana", "BANANAS": "Cooking banana"}


def chat(messages, temperature=0.0, as_json=False):
    body = {"model": MODEL, "messages": messages, "stream": False, "options": {"temperature": temperature}}
    if as_json:
        body["format"] = "json"
    r = requests.post(OLLAMA_URL, json=body, timeout=300)
    r.raise_for_status()
    return r.json()["message"]["content"].strip()


def load_catalog(cur):
    cur.execute("SELECT view_name FROM v_ai_catalog ORDER BY view_name")
    views = [r[0] for r in cur.fetchall()]
    lines, columns = [], {}
    for v in views:
        cur.execute("SELECT column_name, data_type FROM user_tab_columns WHERE table_name = :v ORDER BY column_id", v=v)
        meta = cur.fetchall()
        columns[v] = [c.lower() for c, _ in meta]
        cols = ", ".join(f"{c.lower()} {t.split('(')[0].lower()}" for c, t in meta)
        lines.append(f"- {v.lower()}({cols})\n    {VIEW_NOTES.get(v, '')}")
    cur.execute("SELECT crop_category, LISTAGG(crop_name, ', ') WITHIN GROUP (ORDER BY crop_name) FROM crops GROUP BY crop_category")
    crops = "; ".join(f"{cat}: {names}" for cat, names in cur.fetchall())
    cur.execute("SELECT LISTAGG(district_name, ', ') WITHIN GROUP (ORDER BY district_name) FROM districts")
    districts = cur.fetchone()[0]
    values = (f"Valid crop_name values by crop_category -> {crops}.\n"
              f"Valid district_name values -> {districts}.\n"
              "Valid province_name values -> Kigali City, Southern Province, Western Province, Northern Province, Eastern Province.")
    return views, columns, "\n".join(lines) + "\n" + values


def name_lookup(cur):
    """Map every crop alias / district spelling (upper case) to the official name."""
    cur.execute("SELECT UPPER(a.alias_name), c.crop_name FROM crop_aliases a JOIN crops c ON c.crop_id = a.crop_id "
                "UNION SELECT UPPER(crop_name), crop_name FROM crops")
    crops = dict(cur.fetchall())
    cur.execute("SELECT UPPER(district_name), district_name FROM districts")
    districts = dict(cur.fetchall())
    return crops, districts


def match_name(value, lookup):
    if not value or not str(value).strip() or str(value).lower() in ("null", "none", "any", "all"):
        return None
    v = str(value).strip().upper()
    if v in GENERIC_CROPS and GENERIC_CROPS[v] in lookup.values():
        return GENERIC_CROPS[v]
    if v in lookup:
        return lookup[v]
    if v.endswith("S") and v[:-1] in lookup:          # "potatoes" -> "potato"
        return lookup[v[:-1]]
    close = difflib.get_close_matches(v, lookup.keys(), n=1, cutoff=0.75)
    if close:
        return lookup[close[0]]
    for key, official in lookup.items():              # "irish potatoes" contains "IRISH POTATO"
        if key in v or v in key:
            return official
    return "?" + str(value)                           # unknown name -> no rows


def classify(question):
    menu = "\n".join(f"- {k}: {d}" for k, (d, _) in QUESTION_TYPES.items())
    reply = chat([
        {"role": "system", "content":
            "Classify a question about Rwandan agriculture data. Question types:\n" + menu +
            "\n- other: anything that does not fit the types above\n"
            "Reply ONLY with JSON: {\"type\": <type>, \"crop\": <crop name or null>, "
            "\"district\": <Rwandan district name or null>, \"year\": <4-digit year or null>}. "
            "Copy the crop and district words from the question; use null when the question does not name one."},
        {"role": "user", "content": question}], as_json=True)
    try:
        return json.loads(reply)
    except json.JSONDecodeError:
        return {"type": "other"}


def run_template(conn, qtype, crop, district, year):
    sql = QUESTION_TYPES[qtype][1]
    binds = {"crop": crop, "district": district, "year": year}
    used = set(re.findall(r":(\w+)", sql))
    cur = conn.cursor()
    cur.execute("SET TRANSACTION READ ONLY")
    try:
        cur.execute(sql, {k: v for k, v in binds.items() if k in used})
        cols = [d[0].lower() for d in cur.description]
        rows = cur.fetchall()
    finally:
        conn.rollback()
    shown = sql
    for k in used:   # for display only
        shown = shown.replace(":" + k, "NULL" if binds[k] is None else repr(binds[k]))
    return shown, cols, rows


def validate_sql(sql, allowed_views):
    s = sql.strip().rstrip(";").strip()
    if ";" in s:
        raise ValueError("only one statement is allowed")
    if not re.match(r"^(SELECT|WITH)\b", s, re.I):
        raise ValueError("only SELECT statements are allowed")
    if FORBIDDEN.search(s):
        raise ValueError("statement contains a forbidden keyword: " + FORBIDDEN.search(s).group(0))
    ctes = {m.upper() for m in re.findall(r"\b(\w+)\s+AS\s*\(", s, re.I)}
    sources = re.findall(r"\b(?:FROM|JOIN)\s+([A-Za-z_][\w$#\.]*)", s, re.I)
    for src in sources:
        name = src.split(".")[-1].upper()
        if name not in allowed_views and name not in ctes and name != "DUAL":
            raise ValueError(f"'{src}' is not an allowed view")
    if not sources:
        raise ValueError("the query must read from one of the views")
    return s


def extract_sql(text):
    m = re.search(r"```(?:sql)?\s*(.*?)```", text, re.S | re.I)
    sql = m.group(1) if m else text
    m2 = re.search(r"\b(SELECT|WITH)\b.*", sql, re.S | re.I)
    return m2.group(0).strip() if m2 else sql.strip()


def run_readonly(conn, sql):
    cur = conn.cursor()
    cur.execute("SET TRANSACTION READ ONLY")
    try:
        cur.execute(f"SELECT * FROM ({sql}) FETCH FIRST {MAX_ROWS} ROWS ONLY")
        cols = [d[0].lower() for d in cur.description]
        rows = cur.fetchall()
    finally:
        conn.rollback()   # ends the read-only transaction
    return cols, rows


def ask(conn, user_id, question, verbose=True):
    cur = conn.cursor()
    # 1. role and status checked in PL/SQL (raises ORA-2000x with a clear message)
    cur.callproc("agri_security_pkg.verify_access", [user_id, "ASK_SYSTEM"])
    cur.callproc("agri_security_pkg.log_event", [user_id, "AI_ASSISTANT", None, "ASK_SYSTEM", question[:900]])
    conn.commit()

    if CHANGE_REQUEST.search(question):
        return _report(verbose, question, "-", [], [],
                       "I am a read-only assistant: I can answer questions from the views but I cannot change, "
                       "add or delete any data. Use the agri_ui_pkg procedures (with the right role) to make changes.")

    # 2. the model picks a vetted question type + names (no SQL written by the model)
    crops, districts = name_lookup(cur)
    c = classify(question)
    qtype = c.get("type") if c.get("type") in QUESTION_TYPES else "other"
    crop, district = match_name(c.get("crop"), crops), match_name(c.get("district"), districts)
    # the year is read from the question text itself (more reliable than the model)
    years = [int(y) for y in re.findall(r"\b((?:19|20)\d{2})\b", question)]
    year = years[0] if years else 2025
    needs = QUESTION_TYPES.get(qtype, ("", ""))[1]
    sql, cols, rows, error = None, None, None, None
    def required(b):
        return f":{b}" in needs and f":{b} IS NULL" not in needs
    if qtype != "other" and (required("crop") and not crop or required("district") and not district):
        qtype = "other"                                   # missing a required name -> fallback
    if qtype != "other":
        if (crop or "").startswith("?") or (district or "").startswith("?"):
            answer = f"'{(crop or district)[1:]}' is not a crop or district in this database, so I cannot answer from the data."
            return _report(verbose, question, f"(type {qtype})", [], [], answer)
        if years and year not in DATA_YEARS and not (qtype == "forecast" and year == 2026):
            answer = f"The database only has NISR survey data for 2021-2025, so there is no data for {year}."
            return _report(verbose, question, f"(type {qtype})", [], [], answer)
        sql, cols, rows = run_template(conn, qtype, crop, district, year)
        return _report(verbose, question, sql, cols, rows, _answer(question, cols, rows))

    # 3. fallback for unusual questions: model writes ONE SELECT, strictly validated
    views, columns, catalog = load_catalog(cur)
    system = (
        "You translate questions about Rwandan agriculture into ONE Oracle SQL SELECT statement.\n"
        "Use ONLY these read-only views and columns:\n" + catalog + "\n"
        "Rules: Oracle syntax (FETCH FIRST n ROWS ONLY, no LIMIT). Text values are case sensitive: "
        "district and crop names start with a capital letter (e.g. 'Musanze', 'Irish potato'); "
        "season_code is 'A','B' or 'C'. Survey years are 2021-2025, forecasts are for 2026. "
        "If the year is not given use 2025. Only filter on columns the question mentions; do not add extra filters. "
        "Example: 'Which district produced the most maize in 2024?' -> "
        "SELECT district_name, annual_production_mt FROM v_q1_top_crops_by_district WHERE crop_name = 'Maize' "
        "AND survey_year = 2024 ORDER BY annual_production_mt DESC FETCH FIRST 5 ROWS ONLY. "
        "Example: 'Which districts had the lowest yields in 2025?' -> "
        "SELECT district_name, avg_yield_index FROM v_q5_district_yield_index WHERE survey_year = 2025 "
        "ORDER BY lowest_rank FETCH FIRST 5 ROWS ONLY. "
        "Return the columns needed to answer plus the numbers. Return only the SQL inside ```sql``` and nothing else."
    )
    messages = [{"role": "system", "content": system}, {"role": "user", "content": question}]
    for attempt in range(4):
        reply = chat(messages, temperature=0.0 if attempt == 0 else 0.3)
        try:
            sql = validate_sql(extract_sql(reply), set(views))
            cols, rows = run_readonly(conn, sql)
            error = None
            if rows or attempt == 3:
                break
            messages += [{"role": "assistant", "content": reply},
                         {"role": "user", "content": "That query returned no rows. Check the filter values against the "
                                                     "valid values listed and remove filters the question did not ask for."}]
        except (ValueError, oracledb.DatabaseError) as e:
            error = str(e).split("\n")[0]
            # remind the model of the real columns of the views it tried to use
            used = [v for v in views if re.search(r"\b" + v + r"\b", reply, re.I)]
            hint = " ".join(f"{v.lower()} has only these columns: {', '.join(columns[v])}." for v in used)
            messages += [{"role": "assistant", "content": reply},
                         {"role": "user", "content": f"That query failed: {error}. {hint} Write a corrected query."}]
    if error:
        return _report(verbose, question, sql, [], [],
                       f"I could not build a safe query for this question ({error}). Please rephrase it.")
    return _report(verbose, question, sql, cols, rows, _answer(question, cols, rows))


def _answer(question, cols, rows):
    """The model writes the answer from the returned rows ONLY."""
    if not rows:
        return "The database has no rows for this question, so I cannot answer it from the data."
    data = [dict(zip(cols, [float(v) if isinstance(v, (int, float)) else str(v) for v in r])) for r in rows]
    return chat([
        {"role": "system", "content":
            "You answer the user's question using ONLY the JSON rows given. Never add facts, numbers or "
            "causes that are not in the rows. Round numbers sensibly, mention units (MT, ha, kg/ha, %). "
            "yield_index 100 means the national average. Answer in 1-4 short sentences. "
            "You cannot change data: never say that anything was deleted, updated or added. "
            "If the rows do not answer the question, say so."},
        {"role": "user", "content": f"Question: {question}\nRows from view query:\n{json.dumps(data[:MAX_ROWS], default=str)}"},
    ])


def _report(verbose, question, sql, cols, rows, answer):
    if verbose:
        print("\nQUESTION :", question)
        print("SQL      :", sql if sql else "-")
        if rows:
            print("ROWS     :", len(rows), "| columns:", ", ".join(cols))
            for r in rows[:8]:
                print("           ", tuple(round(v, 2) if isinstance(v, float) else v for v in r))
        print("ANSWER   :", answer)
    return {"question": question, "sql": sql, "columns": cols, "rows": rows, "answer": answer}

def main():
    ap = argparse.ArgumentParser(description="Ask the agricultural database a question in normal words.")
    ap.add_argument("--user", type=int, required=True, help="system user id (1 admin, 2 officer, 3 data entry, 4 inactive)")
    ap.add_argument("question", nargs="*")
    a = ap.parse_args()
    conn = oracledb.connect(**db_params())
    try:
        if a.question:
            ask(conn, a.user, " ".join(a.question))
        else:
            print("Type a question (empty line to quit).")
            while True:
                q = input("\n? ").strip()
                if not q:
                    break
                ask(conn, a.user, q)
    except oracledb.DatabaseError as e:
        print("[ACCESS DENIED / ERROR]", str(e).split("\n")[0])
        sys.exit(1)
    finally:
        conn.close()


if __name__ == "__main__":
    main()

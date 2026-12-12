# ask_web.py  -  serves the project website and answers the live "Ask your system" box on it
# Same ask() logic as notebook/ask_your_system.ipynb, but the answer goes back to the web page.
# Run:  python web_app/ask_web.py   then open  http://127.0.0.1:5000
import getpass, json, os, re, urllib.error, urllib.request
import oracledb
import pandas as pd
from flask import Flask, request, jsonify, send_from_directory

# ---------------------------------------------------------------
# 1. Connect as the read-only AI user (password typed once in the terminal)
# ---------------------------------------------------------------
conn = oracledb.connect(user="ai_reader",
                        password=getpass.getpass("AI_READER password: "),
                        dsn="localhost:1521/XEPDB1")

def run(sql):
    with conn.cursor() as cur:
        cur.execute(sql)
        cols = [c[0].lower() for c in cur.description]
        return pd.DataFrame(cur.fetchmany(50), columns=cols)   # at most 50 rows

# ---------------------------------------------------------------
# 2. The AI model and what it is allowed to know (copied from the notebook)
# ---------------------------------------------------------------
MODEL = "qwen2.5-coder:3b"
OLLAMA_URL = "http://localhost:11434/api/chat"

SCHEMA = """
v_ai_airport_summary(airport_id, airport_name, state, total_strikes, damaging_strikes, risk_flag)
   One row per airport, ALL years together. airport_id is a code like 'KDEN'.
   airport_name is in CAPITALS, like 'DENVER INTL AIRPORT'. state is a 2-letter code like 'CA', 'TX'.
   risk_flag is 'NORMAL' or 'HIGH_RISK'.
v_ai_monthly_strikes(strike_year, strike_month, airport_id, airport_name, state, strikes, damaging_strikes)
   PAST strikes per airport per month, 1990 to 2026. strike_month is a number 1 to 12 (1 = January).
   Use this view for questions about years, months, seasons, trends, or one airport in one year.
   It has one row per airport per month, so ALWAYS use SUM(strikes) with GROUP BY.
v_ai_species_summary(species_name, size_class, strikes, damaging_strikes, damage_rate_pct)
   One row per species (only species with 500+ strikes). species_name is mixed case, like 'Canada goose',
   'Mourning dove', 'Red-tailed hawk', 'Unknown bird - small'. size_class is 'Small', 'Medium' or 'Large'.
v_ai_phase_summary(phase_name, strikes, damaging_strikes, damage_rate_pct)
   One row per flight phase: 'Approach', 'Climb', 'Landing Roll', 'Take-off Run', 'En Route',
   'Departure', 'Descent', 'Local', 'Arrival', 'Taxi', 'Parked'.
v_ai_time_of_day(time_of_day, strikes, damaging_strikes, damage_rate_pct)
   time_of_day is 'Dawn', 'Day', 'Dusk' or 'Night'.
v_ai_predictions(month_label, method, predicted_count, actual_count)
   Strike FORECASTS for the whole country. month_label is text 'YYYY-MM', like '2026-10'.
   method is 'MOVING_AVG' or 'REGRESSION'.
   Rows with actual_count NOT NULL are the test months 2025-09 to 2026-08 (prediction vs what really happened).
   Rows with actual_count IS NULL are the future forecast, 2026-09 onwards.
   Use this view for any question about expected, predicted, forecast, next month or future strikes.
v_ai_repair_costs(strike_year, airport_name, state, species_name, strikes_with_cost, total_cost_usd)
   REPAIR COSTS in US dollars, only for strikes where a cost was reported.
   One row per year, airport and species, so ALWAYS use SUM(total_cost_usd) with GROUP BY.
   Use this view for any question about cost, money, dollars or repairs.
damage_rate_pct is a percent (0 to 100) = damaging_strikes / strikes * 100.
There is NO data about injuries, deaths, aircraft types, airlines or weather.
"""

SYSTEM_SQL = f"""You turn a question about aircraft wildlife strikes in the USA into ONE Oracle SQL query.
Views you may use (nothing else):
{SCHEMA}
Rules (this is ORACLE, not MySQL):
- Answer with the SQL query only: one SELECT, no semicolon, no explanation, no second query.
- For "top n" use ORDER BY ... FETCH FIRST n ROWS ONLY. Never use LIMIT or TOP.
- Text values go in single quotes. Never write AS before a table alias.
- To match names use UPPER(column) LIKE '%WORD%', for airports, states, species and phases.
- Filter by an airport, state or species only if the question names one.
- Only use the column names listed above. Every column in SELECT that is not inside SUM/COUNT/MAX must be in GROUP BY.
- When sorting by a rate, add NULLS LAST.
- Always SELECT the column you ORDER BY, so the number can be shown in the answer.
- If the question cannot be answered from these views (weather, airlines, injuries, flight prices, or not about
  wildlife strikes at all), answer exactly: NO_DATA"""

EXAMPLES = [
    {"role": "user", "content": "Which 5 airports have the most strikes?"},
    {"role": "assistant", "content": "SELECT airport_id, airport_name, total_strikes FROM v_ai_airport_summary ORDER BY total_strikes DESC FETCH FIRST 5 ROWS ONLY"},
    {"role": "user", "content": "How many strikes happened each year since 2020?"},
    {"role": "assistant", "content": "SELECT strike_year, SUM(strikes) AS strikes FROM v_ai_monthly_strikes WHERE strike_year >= 2020 GROUP BY strike_year ORDER BY strike_year"},
    {"role": "user", "content": "Which month of the year has the most damaging strikes in Texas?"},
    {"role": "assistant", "content": "SELECT strike_month, SUM(damaging_strikes) AS damaging_strikes FROM v_ai_monthly_strikes WHERE state = 'TX' GROUP BY strike_month ORDER BY damaging_strikes DESC FETCH FIRST 1 ROWS ONLY"},
    {"role": "user", "content": "How dangerous are geese?"},
    {"role": "assistant", "content": "SELECT species_name, strikes, damaging_strikes, damage_rate_pct FROM v_ai_species_summary WHERE UPPER(species_name) LIKE '%GOOSE%' ORDER BY strikes DESC"},
    {"role": "user", "content": "How many strikes are expected in October 2026?"},
    {"role": "assistant", "content": "SELECT month_label, method, ROUND(predicted_count) AS expected_strikes FROM v_ai_predictions WHERE month_label = '2026-10'"},
    {"role": "user", "content": "Which 3 species cost the most in repairs?"},
    {"role": "assistant", "content": "SELECT species_name, SUM(total_cost_usd) AS total_cost_usd FROM v_ai_repair_costs GROUP BY species_name ORDER BY total_cost_usd DESC FETCH FIRST 3 ROWS ONLY"},
    {"role": "user", "content": "What was the weather during the strikes?"},
    {"role": "assistant", "content": "NO_DATA"},
]

SYSTEM_ANSWER = """Answer the question in one or two plain sentences using ONLY the rows given.
Do not add any fact, number or reason that is not in the rows.
Always say the number from the rows (count, rate or cost).
strike_month 1 means January, 12 means December.
month_label '2026-09' means September 2026. predicted_count or expected_strikes is the number of strikes the
system predicts for that month; actual_count is what really happened (empty for future months).
Costs are in US dollars and only include strikes where a repair cost was reported; say so.
If the rows do not answer the question, reply: I don't have data for that."""

# Safety layer 1: a question with none of these words is outside our data
TOPIC_WORDS = ["strike", "struck", "hit", "collision", "incident", "airport", "airfield", "runway", "state",
               "bird", "species", "animal", "wildlife", "deer", "goose", "geese", "gull", "hawk", "dove",
               "pigeon", "owl", "eagle", "bat", "swallow", "duck", "coyote", "damage", "danger", "risk",
               "safe", "phase", "approach", "climb", "landing", "take-off", "takeoff", "descent", "taxi",
               "dawn", "dusk", "night", "day", "time", "month", "year", "season", "summer", "winter",
               "spring", "autumn", "fall", "trend", "expected", "forecast", "predict", "future",
               "aircraft", "plane", "flight", "cost", "money", "repair", "dollar", "expensive"]

def on_topic(question):
    q = question.lower()
    return any(word in q for word in TOPIC_WORDS)

# ---------------------------------------------------------------
# 3. Talk to the local AI model (temperature 0 = no creativity)
# ---------------------------------------------------------------
TIMEOUT = 120   # seconds to wait for one AI reply; after that we show an error instead of hanging

def ollama(messages):
    body = json.dumps({"model": MODEL, "messages": messages, "stream": False,
                       "keep_alive": "60m",                      # keep the model in memory for the demo
                       "options": {"temperature": 0}}).encode()
    req = urllib.request.Request(OLLAMA_URL, data=body, headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as r:
            return json.loads(r.read())["message"]["content"].strip()
    except urllib.error.HTTPError as e:                 # Ollama answered with an error, e.g. model not found
        raise RuntimeError(f"Ollama error {e.code}. Is the model pulled? Run: ollama pull {MODEL}")
    except urllib.error.URLError as e:                  # Ollama is not running (or too slow)
        if isinstance(e.reason, TimeoutError):
            raise RuntimeError(f"The AI model did not answer within {TIMEOUT} seconds. Ask again.")
        raise RuntimeError("Cannot reach Ollama at localhost:11434. Open the Ollama app and try again.")
    except TimeoutError:                                # the model took too long
        raise RuntimeError(f"The AI model did not answer within {TIMEOUT} seconds. Ask again "
                           "(the first question loads the model and is the slowest).")

# ---------------------------------------------------------------
# 4. Safety layer 2: the Python check (same as the notebook)
# ---------------------------------------------------------------
FORBIDDEN = r"\b(INSERT|UPDATE|DELETE|MERGE|DROP|ALTER|CREATE|GRANT|REVOKE|TRUNCATE|EXECUTE|EXEC|BEGIN|COMMIT|CALL)\b"

def check_sql(text):
    """Return one safe SQL query, or raise ValueError with the reason it was refused."""
    text = re.sub(r"```(sql)?", "", text, flags=re.I).strip()
    if re.search(FORBIDDEN, text, re.I):
        raise ValueError("the query would change data")
    m = re.search(r"\b(SELECT|WITH)\b.*", text, re.I | re.S)
    if not m:
        raise ValueError("it is not a SELECT query")
    sql = m.group(0).split(";")[0]
    sql = re.split(r"\n\s*\n", sql)[0]
    sql = re.split(r"\n\s*SELECT\b", sql, flags=re.I)[0].strip()
    sql = re.sub(r"\bLIMIT\s+(\d+)\s*$", r"FETCH FIRST \1 ROWS ONLY", sql, flags=re.I)
    no_extract = re.sub(r"EXTRACT\s*\(\s*\w+\s+FROM", "EXTRACT(", sql, flags=re.I)
    sources = re.findall(r"\b(?:FROM|JOIN)\s+([A-Za-z_][\w$.]*)", no_extract, re.I)
    bad = [s for s in sources if not s.lower().split(".")[-1].startswith("v_ai_")]
    if bad:
        raise ValueError("it reads " + ", ".join(bad) + ", but only the v_ai_ views are allowed")
    return re.sub(r"(?<![\w.])(v_ai_\w+)", r"wildlife.\1", sql, flags=re.I)

# ---------------------------------------------------------------
# 5. ask(): the notebook's ask(), but it RETURNS the result instead of printing it
#    result = {"answer": text, "sql": last SQL, "tries": [failed tries], "table": rows}
# ---------------------------------------------------------------
NO_DATA_MSG = ("Sorry, I can't answer that from this system. I only know the FAA wildlife strike data: "
               "airports, states, species, months and years, flight phases, time of day, repair costs and strike forecasts.")
MAX_TRIES = 3   # first try + 2 corrections

def ask(question):
    result = {"answer": "", "sql": "", "tries": [], "table": None}
    if not on_topic(question):
        result["answer"] = NO_DATA_MSG
        return result
    messages = [{"role": "system", "content": SYSTEM_SQL}] + EXAMPLES + [{"role": "user", "content": question}]

    for attempt in range(1, MAX_TRIES + 1):
        reply = ollama(messages)
        if "NO_DATA" in reply.upper():
            result["answer"] = NO_DATA_MSG
            return result
        try:
            sql = check_sql(reply)
            result["sql"] = sql
            rows = run(sql)
            break                                    # it worked, stop trying
        except ValueError as e:                      # our Python check refused it
            if "change data" in str(e):
                result["answer"] = "REFUSED: " + str(e)
                return result
            problem = "Your query was refused because " + str(e)
        except oracledb.DatabaseError as e:          # Oracle refused it, e.g. ORA-00904
            problem = "Oracle gave this error: " + str(e).split("\n")[0]
        result["tries"].append(f"Try {attempt} failed: {problem}")
        # Self-correction: show the AI its own query and the error, and ask for a fixed one
        messages += [{"role": "assistant", "content": reply},
                     {"role": "user", "content": problem + ". Write ONE corrected Oracle query using only the "
                                                 "views and columns listed. SQL only."}]
    else:                                            # all tries failed
        result["answer"] = f"Sorry, I could not answer that safely from the wildlife views (last problem: {problem})."
        return result

    if rows.empty:
        result["answer"] = "The data has no rows for that, so I can't answer it."
        return result
    result["answer"] = ollama([{"role": "system", "content": SYSTEM_ANSWER},
                               {"role": "user", "content": f"Question: {question}\nRows:\n{rows.head(30).to_string(index=False)}"}])
    result["table"] = rows.head(10).to_html(index=False, border=0)
    return result

# ---------------------------------------------------------------
# 6. The web server (Flask)
#    /          -> the project website (website/index.html)
#    /img/...   -> the screenshots used by the website
#    /ask       -> the Ask box on the website sends the question here and gets JSON back
# ---------------------------------------------------------------
WEBSITE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "website")
app = Flask(__name__)

@app.route("/")
def home():
    return send_from_directory(WEBSITE, "index.html")

@app.route("/img/<path:name>")
def image(name):
    return send_from_directory(os.path.join(WEBSITE, "img"), name)

@app.route("/ask", methods=["POST"])
def ask_route():
    question = request.get_json()["question"].strip()
    try:
        result = ask(question)
    except Exception as e:                       # e.g. Ollama not running or too slow
        result = {"answer": "Error: " + str(e), "sql": "", "tries": [], "table": None}
    print("QUESTION:", question, "| ANSWER:", result["answer"])   # also log it in the terminal
    return jsonify(result)

if __name__ == "__main__":
    print(f"Loading the AI model {MODEL} (the first time can take a minute)...")
    try:
        ollama([{"role": "user", "content": "Say OK"}])   # warm-up, so the first real question is fast
        print("AI model ready.")
    except Exception as e:
        print("WARNING:", e)
    print("Open http://127.0.0.1:5000 in the browser")
    app.run(host="127.0.0.1", port=5000, debug=False)

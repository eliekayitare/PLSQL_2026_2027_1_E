import re

WRITE_WORDS = re.compile(
    r"\b(delete|drop|update|insert|remove|truncate|alter|change|modify|create|grant|revoke|erase|overwrite|merge|rename)\b",
    re.I,
)

GENERIC = {"circuit", "autodromo", "international", "street", "grand", "prix", "speedway", "park",
           "raceway", "motor", "racing", "team", "city", "internacional"}

INTENTS = {
    "collisions": ["collision", "crash", "collide"],
    "reliability": ["mechanical", "reliab", "failure", "engine", "gearbox", "brake", "suspension", "breakdown"],
    "warnings": ["warning", "predict", "forecast", "next season", "2023", "likely"],
    "era": ["era", "decade", "over time", "trend", "history", "older", "modern"],
    "altitude": ["altitude", "elevation"],
    "dnf": ["dnf", "retire", "did not finish", "retirement"],
    "status": ["certif", "suspend", "approved", "flagged", "high_risk", "high risk"],
    "load": ["load", "rejected", "cleaning", "cleaned", "staging", "data quality"],
}

DEF_KEYS = {
    "starter": ["starter"],
    "collision": ["collision"],
    "mechanical failure": ["mechanical"],
    "dnf": ["dnf", "did not finish"],
    "cause data limit": ["cause", "retired", "limit"],
    "speed data limit": ["speed"],
    "risk level": ["risk level", "high", "medium", "low"],
}

DATA_WORDS = re.compile(r"\b(rate|highest|lowest|most|least|top|which|how many|percent|per|show|list)\b", re.I)
DEF_START = re.compile(r"\b(what is|what does|what are|what do|define|definition|meaning|explain|mean)\b", re.I)

TOPICS = [
    "collision rates by circuit", "mechanical reliability of constructors", "2023 failure warnings",
    "DNF rate by era", "altitude and DNF", "DNF rate by circuit", "circuit risk and certification status",
    "the data load report", "definitions (starter, collision, mechanical failure, DNF, risk level)",
]

SUGGESTIONS = [
    "Which circuits have the highest collision rate?",
    "How reliable is Ferrari?",
    "Which constructors have a HIGH risk warning for 2023?",
    "Show DNF by era",
    "What is a DNF?",
    "Which circuits are flagged high risk?",
    "Delete all results for Monaco",
]


def find_entities(question, names):
    q = question.lower()
    full = [n for n in names if n.lower() in q]
    if full:
        return [n for n in full if not any(n != m and n.lower() in m.lower() for m in full)]
    words = set(re.findall(r"[a-z]+", q))
    hits = []
    for n in names:
        toks = [t for t in re.findall(r"[a-z]+", n.lower()) if len(t) >= 4 and t not in GENERIC]
        if any(t in words for t in toks):
            hits.append(n)
    return hits


def find_top(question, default=5):
    m = re.search(r"\btop\s+(\d+)", question.lower())
    n = int(m.group(1)) if m else default
    return max(1, min(n, 20))


def find_years(question):
    return [int(y) for y in re.findall(r"\b(19[5-9]\d|20[0-2]\d)\b", question)]


def route(question):
    q = question.lower()
    if WRITE_WORDS.search(q):
        return {"kind": "refuse_write"}
    if DEF_START.search(q) and not DATA_WORDS.search(q):
        terms = [t for t, keys in DEF_KEYS.items() if any(k in q for k in keys)]
        if terms:
            return {"kind": "definition", "terms": terms}
    scores = {name: sum(1 for k in keys if k in q) for name, keys in INTENTS.items()}
    best = max(scores, key=lambda k: scores[k])
    if scores[best] == 0:
        return {"kind": "unknown"}
    return {"kind": best}


class AskEngine:
    def __init__(self, backend):
        self.backend = backend
        self.constructors = []
        self.circuits = []
        self.definitions = []

    def load_names(self):
        if self.constructors and self.circuits and self.definitions:
            return
        self.constructors = [r[0] for r in self.backend.select("SELECT DISTINCT constructor_name FROM v_ai_constructor_failures")[1]]
        self.circuits = [r[0] for r in self.backend.select("SELECT circuit_name FROM v_ai_circuit_status")[1]]
        self.definitions = self.backend.select("SELECT term, definition FROM v_ai_definitions")[1]

    def table(self, sql, binds, source, note, headline):
        columns, rows = self.backend.select(sql, binds)
        return {"headline": headline, "columns": columns, "rows": rows, "text": None, "source": source, "note": note}

    def text(self, message, source=None, note=None):
        return {"headline": None, "columns": [], "rows": [], "text": message, "source": source, "note": note}

    def ask(self, question):
        question = (question or "").strip()
        if not question:
            return self.text("Type a question first.")
        if len(question) > 300:
            return self.text("Please keep the question under 300 characters.")
        self.load_names()
        r = route(question)
        kind = r["kind"]
        if kind == "refuse_write":
            return self.text("I can only read data. I cannot change, delete or add anything.")
        if kind == "unknown":
            return self.text("I cannot answer that from the data I am allowed to read. I can answer about: " + "; ".join(TOPICS) + ".")
        if kind == "definition":
            rows = [[t, d] for t, d in self.definitions if t in r["terms"]]
            return {"headline": "Definitions", "columns": ["term", "definition"], "rows": rows, "text": None,
                    "source": "v_ai_definitions", "note": None}
        return getattr(self, "answer_" + kind)(question)

    def answer_collisions(self, question):
        hits = find_entities(question, self.circuits)
        note = "Seasons 1950 to 2022 only (cause data ends in 2022). Collision rate = collisions per 100 starters."
        if len(hits) > 1:
            return self.text("More than one circuit matches: " + ", ".join(hits) + ". Please name one.")
        if len(hits) == 1:
            return self.table("SELECT circuit_name, races_held, collisions, collision_rate_pct FROM v_ai_circuit_collisions WHERE circuit_name = :c",
                              {"c": hits[0]}, "v_ai_circuit_collisions", note, "Collision record for " + hits[0])
        n = find_top(question)
        return self.table("SELECT circuit_name, races_held, collisions, collision_rate_pct FROM v_ai_circuit_collisions WHERE races_held >= 5 ORDER BY collision_rate_pct DESC FETCH FIRST :n ROWS ONLY",
                          {"n": n}, "v_ai_circuit_collisions", note + " Only circuits with at least 5 races.", "Highest collision rates")

    def answer_reliability(self, question):
        years = find_years(question)
        if years and max(years) > 2022:
            return self.text("Mechanical failure causes are only recorded up to 2022. From 2023 the dataset has no cause for retirements.")
        y1, y2 = (min(years), max(years)) if years else (2018, 2022)
        note = "Seasons " + str(y1) + " to " + str(y2) + ". Mechanical failure = engine, gearbox, brakes or suspension."
        hits = find_entities(question, self.constructors)
        if len(hits) > 1:
            return self.text("More than one constructor matches: " + ", ".join(hits) + ". Please name one.")
        if len(hits) == 1:
            return self.table("SELECT season_year, entries, mechanical_failures, failure_rate_pct FROM v_ai_constructor_failures WHERE constructor_name = :c AND season_year BETWEEN :a AND :b ORDER BY season_year",
                              {"c": hits[0], "a": y1, "b": y2}, "v_ai_constructor_failures", note, "Mechanical failures for " + hits[0])
        n = find_top(question)
        minimum = 10 if y1 == y2 else 20
        return self.table("SELECT constructor_name, SUM(entries) AS entries, SUM(mechanical_failures) AS failures, ROUND(100 * SUM(mechanical_failures) / SUM(entries), 2) AS rate_pct FROM v_ai_constructor_failures WHERE season_year BETWEEN :a AND :b GROUP BY constructor_name HAVING SUM(entries) >= :m ORDER BY rate_pct DESC FETCH FIRST :n ROWS ONLY",
                          {"a": y1, "b": y2, "m": minimum, "n": n}, "v_ai_constructor_failures",
                          note + " Only constructors with at least " + str(minimum) + " entries.",
                          "Least reliable constructors (failures per 100 entries)")

    def answer_warnings(self, question):
        years = find_years(question)
        if years and years[0] != 2023:
            return self.text("Predictions are stored for the 2023 season only.")
        hits = find_entities(question, self.constructors)
        if len(hits) > 1:
            return self.text("More than one constructor matches: " + ", ".join(hits) + ". Please name one.")
        n = find_top(question, 10)
        sql = ("SELECT constructor_name, circuit_name, target_round, ROUND(100 * logistic_probability, 1) AS logistic_pct, "
               "ROUND(100 * moving_avg_probability, 1) AS moving_avg_pct, logistic_risk FROM v_ai_warnings "
               "WHERE target_year = 2023 AND logistic_risk = 'HIGH'")
        binds = {"n": n}
        if hits:
            sql += " AND constructor_name = :c"
            binds["c"] = hits[0]
        note = ("Two methods are stored (moving average and logistic regression). On the 2018 to 2022 test the two scored almost "
                "the same and had little skill beyond the base rate, so treat a warning as a screening signal, not a certainty.")
        result = self.table(sql + " ORDER BY logistic_probability DESC FETCH FIRST :n ROWS ONLY", binds,
                            "v_ai_warnings", note, "HIGH risk warnings for 2023")
        if not result["rows"]:
            return self.text("No HIGH risk warnings for 2023" + (" for " + hits[0] if hits else "") + ".", "v_ai_warnings", note)
        return result

    def answer_era(self, question):
        return self.table("SELECT era, entries, dnfs, dnf_rate_pct, mechanical_rate_pct, collision_rate_pct FROM v_ai_era_dnf ORDER BY era",
                          {}, "v_ai_era_dnf", "DNF rate uses all seasons. Mechanical and collision rates use seasons up to 2022 only.", "DNF rate by era")

    def answer_altitude(self, question):
        n = find_top(question, 10)
        return self.table("SELECT circuit_name, country, altitude_m, entries, dnf_rate_pct FROM v_ai_circuit_profile WHERE altitude_m IS NOT NULL AND entries >= 100 ORDER BY altitude_m DESC FETCH FIRST :n ROWS ONLY",
                          {"n": n}, "v_ai_circuit_profile",
                          "Highest circuits with at least 100 entries. In the project analysis the link between altitude and DNF rate was weak (r = 0.165 over 46 circuits).",
                          "Highest-altitude circuits and their DNF rate")

    def answer_dnf(self, question):
        hits = find_entities(question, self.circuits)
        note = "All seasons 1950 to 2026. DNF = a starter whose status is not finished or lapped."
        if len(hits) > 1:
            return self.text("More than one circuit matches: " + ", ".join(hits) + ". Please name one.")
        if len(hits) == 1:
            return self.table("SELECT circuit_name, entries, dnfs, dnf_rate_pct FROM v_ai_circuit_profile WHERE circuit_name = :c",
                              {"c": hits[0]}, "v_ai_circuit_profile", note, "DNF record for " + hits[0])
        n = find_top(question)
        return self.table("SELECT circuit_name, entries, dnfs, dnf_rate_pct FROM v_ai_circuit_profile WHERE entries >= 100 ORDER BY dnf_rate_pct DESC FETCH FIRST :n ROWS ONLY",
                          {"n": n}, "v_ai_circuit_profile", note + " Only circuits with at least 100 entries.", "Highest DNF rates")

    def answer_status(self, question):
        columns, rows = self.backend.select("SELECT risk_status, certification_status, COUNT(*) AS circuits FROM v_ai_circuit_status GROUP BY risk_status, certification_status ORDER BY risk_status, certification_status")
        flagged = [r[0] for r in self.backend.select("SELECT circuit_name FROM v_ai_circuit_status WHERE risk_status = 'HIGH_RISK' ORDER BY circuit_name")[1]]
        extra = "Circuits flagged HIGH_RISK: " + (", ".join(flagged) if flagged else "none")
        return {"headline": "Circuit risk and certification status", "columns": columns, "rows": rows, "text": None,
                "source": "v_ai_circuit_status", "note": extra}

    def answer_load(self, question):
        return self.table("SELECT source_file, rows_staged, rows_loaded, rows_rejected, rows_flagged FROM v_ai_load_summary ORDER BY source_file",
                          {}, "v_ai_load_summary", "Rejected rows are kept in a separate table with the reason.", "Data load report")

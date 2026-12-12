"""
ask_system.py - "Ask your system" for the Rwanda Wildlife Sightings Tracker.

Safety design (easy to explain):
  1. It connects as ai_reader, an Oracle user that can only SELECT six ai_ views.
  2. Every question is matched to ONE fixed query that is written below.
     The question text is never put inside SQL. Values go in as bind variables.
  3. Every answer names the view it came from.
  4. If no fixed query fits, it says "I don't have that data". It never guesses.

Run:  python ask_system.py
"""
import getpass
import re
import sys

import oracledb

OWNER = "wildlife_owner"
DSN = "localhost:1521/XEPDB1"
USER = "ai_reader"

MONTHS = ["january", "february", "march", "april", "may", "june", "july",
          "august", "september", "october", "november", "december"]

# Words that ask for something the views do not contain or for a change of data.
BLOCKED_WORDS = {
    "delete": "I can only read data, never change it.",
    "update": "I can only read data, never change it.",
    "insert": "I can only read data, never change it.",
    "drop": "I can only read data, never change it.",
    "observer": "Observer names are not in my data, for privacy.",
    "recorded by": "Observer names are not in my data, for privacy.",
    "who saw": "Observer names are not in my data, for privacy.",
    "who logged": "User and observer names are not in my data, for privacy.",
}


def show(title, cols, rows, source):
    print(f"\n{title}")
    if not rows:
        print("  (no rows)")
    else:
        widths = [max(len(str(c)), *(len(str(r[i])) for r in rows)) for i, c in enumerate(cols)]
        print("  " + "  ".join(str(c).ljust(widths[i]) for i, c in enumerate(cols)))
        for r in rows:
            print("  " + "  ".join(str(v).ljust(widths[i]) for i, v in enumerate(r)))
    print(f"  Source: {source}")


def nothing():
    print("\nI don't have that data. I can answer about: top species, sightings of a "
          "species, protected species per park or month, thresholds (below/OK), "
          "provinces, and total sightings. Type 'help' for examples.")


class Asker:
    def __init__(self, conn):
        self.cur = conn.cursor()
        self.cur.execute(f"SELECT DISTINCT species_name FROM {OWNER}.ai_species_yearly")
        # longest names first, so a long name is found before a short one inside it
        self.species = sorted((r[0] for r in self.cur.fetchall()), key=len, reverse=True)
        self.cur.execute(f"SELECT province FROM {OWNER}.ai_province_summary")
        self.provinces = [r[0] for r in self.cur.fetchall()]

    def q(self, sql, binds=None):
        self.cur.execute(sql, binds or {})
        return [tuple(r) for r in self.cur.fetchall()]

    def latest_threshold_year(self):
        return self.q(f"SELECT MAX(event_year) FROM {OWNER}.ai_threshold_status")[0][0]

    def answer(self, text):
        t = text.lower().strip()
        if t in ("help", "?"):
            print("\nExamples:\n  top species\n  top species in 2024\n  how many sightings of "
                  "Gorilla beringei\n  which protected species are below their threshold\n"
                  "  protected sightings per park\n  which month has the most protected sightings\n"
                  "  sightings in Eastern Province\n  total sightings in 2023")
            return
        for word, msg in BLOCKED_WORDS.items():
            if word in t:
                print("\n" + msg)
                return

        year_m = re.search(r"\b(19|20)\d{2}\b", t)
        year = int(year_m.group()) if year_m else None
        species = next((s for s in self.species if s.lower() in t), None)
        province = next((p for p in self.provinces if p.lower() in t), None)

        if species:
            if re.search(r"threshold|below|alert|low", t):
                rows = self.q(f"SELECT event_year, sightings, min_sightings, status "
                              f"FROM {OWNER}.ai_threshold_status "
                              f"WHERE species_name = :s ORDER BY event_year", {"s": species})
                if rows:
                    show(f"{species} against its threshold",
                         ["year", "sightings", "threshold", "status"], rows, "ai_threshold_status")
                    return
            sql = (f"SELECT event_year, sightings FROM {OWNER}.ai_species_yearly "
                   f"WHERE species_name = :s ")
            binds = {"s": species}
            if year:
                sql += "AND event_year = :y "
                binds["y"] = year
            rows = self.q(sql + "ORDER BY event_year", binds)
            show(f"Sightings of {species}" + (f" in {year}" if year else " per year"),
                 ["year", "sightings"], rows, "ai_species_yearly")
        elif re.search(r"threshold|below|alert|low", t):
            y = year or self.latest_threshold_year()
            rows = self.q(f"SELECT species_name, sightings, min_sightings, status "
                          f"FROM {OWNER}.ai_threshold_status WHERE event_year = :y "
                          f"ORDER BY status, species_name", {"y": y})
            show(f"Protected species against their thresholds in {y}",
                 ["species", "sightings", "threshold", "status"], rows, "ai_threshold_status")
        elif "park" in t:
            rows = self.q(f"SELECT park_name, SUM(sightings) FROM {OWNER}.ai_protected_by_park "
                          f"GROUP BY park_name ORDER BY 2 DESC")
            show("Protected-species sightings per park", ["park", "sightings"], rows,
                 "ai_protected_by_park")
        elif re.search(r"month|peak|when", t):
            rows = self.q(f"SELECT month_name, SUM(sightings) FROM {OWNER}.ai_protected_by_month "
                          f"GROUP BY event_month, month_name ORDER BY event_month")
            show("Protected-species sightings per month (all years)", ["month", "sightings"],
                 rows, "ai_protected_by_month")
        elif province or "province" in t:
            if province:
                rows = self.q(f"SELECT province, sightings, species FROM {OWNER}.ai_province_summary "
                              f"WHERE province = :p", {"p": province})
            else:
                rows = self.q(f"SELECT province, sightings, species FROM {OWNER}.ai_province_summary "
                              f"ORDER BY sightings DESC")
            show("Sightings per province", ["province", "sightings", "species"], rows,
                 "ai_province_summary")
        elif re.search(r"top|most|common", t):
            sql = f"SELECT species_name, SUM(sightings) FROM {OWNER}.ai_species_yearly "
            binds = {}
            if year:
                sql += "WHERE event_year = :y "
                binds["y"] = year
            rows = self.q("SELECT * FROM (" + sql + "GROUP BY species_name ORDER BY 2 DESC) "
                          "WHERE ROWNUM <= 10", binds)
            show("Top 10 species" + (f" in {year}" if year else ""), ["species", "sightings"],
                 rows, "ai_species_yearly")
        elif re.search(r"total|how many|count", t):
            sql = f"SELECT COUNT(*) FROM {OWNER}.ai_sightings_clean "
            binds = {}
            if year:
                sql += "WHERE event_year = :y"
                binds["y"] = year
            rows = self.q(sql, binds)
            show("Total clean sightings" + (f" in {year}" if year else ""), ["sightings"], rows,
                 "ai_sightings_clean")
        else:
            nothing()


def main():
    password = getpass.getpass(f"Password for {USER}: ")
    try:
        conn = oracledb.connect(user=USER, password=password, dsn=DSN)
    except oracledb.Error as e:
        print("Could not connect:", e)
        sys.exit(1)
    asker = Asker(conn)
    print("Ask your system (read-only). Type 'help' for examples, 'quit' to stop.")
    while True:
        try:
            text = input("\n> ")
        except (EOFError, KeyboardInterrupt):
            break
        if text.strip().lower() in ("quit", "exit"):
            break
        if not text.strip():
            continue
        try:
            asker.answer(text)
        except oracledb.Error as e:
            print("Database error:", e)
    conn.close()


if __name__ == "__main__":
    main()

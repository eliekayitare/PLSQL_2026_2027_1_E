# JetTurn — Single-Airline Aircraft Turnaround and Gate Readiness System

**Course:** INSY 8311 — Database Development with PL/SQL
**Lecturer:** Elie Kayitare
**Student:** Murerwa Hornella
**Student ID:** 28229
**Group:** E
**Submission Date:** December 2026

---

## Note on Data Source

The original proposal described using RwandAir flights at Kigali International Airport (KGL). During implementation the project kept the same single-airline turnaround design but switched the demo dataset to Southwest Airlines (WN) operating across US airports. The reasons were:

1. Southwest publishes a clean and complete flight dataset in the public domain (94,097 rows) that lets every feature be tested with real numbers.
2. RwandAir does not publish an equivalent public dataset.
3. The database schema, business rules, triggers, views, and prediction model are airline-neutral. They would work the same way on RwandAir KGL data if that data were made available. Only the staff records, aircraft registrations, and the single row in the `airlines` table would differ.

The system itself has not changed from the proposal; only the dataset used to demonstrate it has.

---

## What this project does

JetTurn is a flight operations system for a single airline. It helps the airline:

1. Keep track of every flight from takeoff to landing
2. Manage gate assignments and the boarding process
3. Record ground crew tasks during aircraft turnaround such as cleaning, fueling, and baggage handling
4. Watch for tight turnarounds and alert staff before delays happen
5. Record the reason for every delay automatically
6. Predict the chance that an upcoming flight will be delayed
7. Answer plain English questions about the data using an AI assistant

Everything runs on top of an Oracle database using PL/SQL for the business rules. There is also a simple website for day-to-day use and a public dashboard for management.

---

## Live Links

**Interactive Dashboard (Looker Studio):**
https://datastudio.google.com/reporting/70a38d28-6086-4813-9c0f-984fa1915681

**GitHub Repository:**
https://github.com/eliekayitare/PLSQL_2026_2027_1_E
Branch: `28229_hornella_murerwa_finalproject`
Folder: `FinalProject/`

---

## Tools Used

| Area | Tool |
|---|---|
| Database | Oracle Database 21c Express Edition |
| Database language | PL/SQL (packages, procedures, triggers, views) |
| SQL editor | Oracle SQL Developer |
| Data file | `airlines_delay.csv` (94,097 Southwest flights) |
| Web interface | Python with Streamlit |
| Notebook analysis | Jupyter Notebook (through Anaconda) |
| Charts in notebook | Matplotlib |
| AI question and answer | Groq API (`openai/gpt-oss-120b` model) |
| Public dashboard | Looker Studio (formerly Google Data Studio) |
| Version control | Git and GitHub |

---

## Database Design (17 Tables)

The database keeps all flight operations data in one place. The main groups of tables are:

**People and access**
- `roles` — the three job types: operations manager, gate agent, ground crew
- `staff` — every staff member with their username and role

**Fleet and places**
- `airlines` — the airline record
- `airports` — every airport the airline uses
- `aircraft` — every plane with its registration number
- `gates` — the gates at each airport

**Flight operations**
- `flights` — every scheduled flight with its timing and status
- `gate_assignments` — which gate each flight uses
- `boarding_status` — where each flight is in the boarding process
- `ground_task_types` — the types of work ground crew do
- `flight_tasks` — the actual tasks done for each flight

**Delays and problems**
- `delay_codes` — the reasons a flight can be delayed
- `flight_delays` — which flights were delayed and why
- `alerts` — warnings the system creates such as tight turnarounds

**History and loading**
- `audit_log` — a record of who changed what and when
- `stg_flights_raw` — the raw rows from the CSV before cleaning
- `load_rejections` — rows that failed validation during loading

A full ER diagram is in `ER_DIAGRAM.md`.

---

## PL/SQL Components

### Packages

**`jetturn_session`** — handles who is logged in
- `login(username, password)` — signs a staff member in
- `require_role(role_name)` — blocks actions if the user does not have the right role
- `require_login` — blocks actions when nobody is signed in

**`jetturn_core`** — the day to day business operations
- `start_task` — ground crew starts a turnaround task
- `complete_task` — ground crew finishes a task
- `assign_gate` — gate agent assigns a gate to a flight
- `open_boarding` — gate agent opens boarding
- `close_boarding` — gate agent closes boarding
- `log_delay` — records a delay with its reason
- `show_flight_status` — prints the full picture of a flight

All procedures check who is logged in and whether they have permission before doing anything. They also raise clear error messages when rules are broken.

### Triggers

1. **`trg_alert_tight_turnaround`** — warns if less than 30 minutes between arrival and the next takeoff
2. **`trg_auto_delay_escalation`** — records a delay automatically when a flight leaves late
3. **`trg_update_flight_delay_flag`** — marks a flight as delayed when a delay is logged
4. **`trg_block_boarding_revert`** — stops anyone moving a flight backwards in the boarding steps
5. **`trg_audit_gate_update`** — writes to the audit log when a gate assignment changes
6. **`trg_audit_flight_change`** — writes to the audit log when a flight record changes
7. **`trg_audit_staff_change`** — writes to the audit log when a staff record changes

### Analytical Views

- `v_delay_by_hour` — delay rate for each hour of the day
- `v_delay_by_aircraft_type` — delay rate by plane type
- `v_ontime_by_shift` — on-time performance per shift (morning, afternoon, night)
- `v_delay_by_dow` — delay rate for each day of the week
- `v_delay_by_route` — delay rate by origin-destination pair
- `v_prediction_accuracy` — how well the prediction is doing

### Delay Prediction

Two simple prediction methods are built in:

- **Method 1 (by hour):** 71.4% accurate
- **Method 2 (by hour and day of week):** 71.73% accurate

The `check_delay_risk` procedure takes a flight's hour and day of week and tells the user whether that flight is likely to be delayed.

---

## Data Loading

The project loads 94,097 real flight records from `airlines_delay.csv`:

1. The CSV sits in `C:\JetTurnData\`
2. An Oracle external table reads the file directly
3. A cleaning procedure (`load_flights_clean`) checks every row:
   - Skips rows with missing required fields
   - Skips rows with impossible values such as negative times or bad airport codes
   - Puts good rows into `flights` and bad rows into `load_rejections`
4. Uses `BULK COLLECT` and `FORALL` to load the data quickly (5,000 rows at a time)

---

## User Interface — the Streamlit Website

The file `jetturn_app.py` runs a simple website with seven pages:

1. **Login** — staff sign in with username and password
2. **Dashboard** — the main numbers for today
3. **Ground Operations** — ground crew start and finish tasks
4. **Gate and Boarding** — gate agents manage gates and boarding
5. **Analytics** — on-time rates by shift, day of week, hour, and route
6. **Prediction** — the user types in a flight time and gets the delay risk
7. **AI Assistant** — the user asks a question in plain English and the system answers using the real data

### How to Start the Website

Open Anaconda Prompt, then:

```
cd C:\path\to\FinalProject
streamlit run jetturn_app.py
```

The website opens in the browser at `http://localhost:8501`.

---

## AI Feature

The "Ask Your System" page lets the user type questions such as:

- Which day of the week has the most delays?
- What is our on-time rate for morning flights?
- Which plane type is late most often?

The system takes the question, pulls the right numbers from the database views, and uses the Groq language model (`openai/gpt-oss-120b`) to turn the answer into a plain English sentence.

**Note about the API key:**
The key in `jetturn_app.py` and `jetturn_analysis.ipynb` is a placeholder (`PASTE_YOUR_KEY_HERE`). A real Groq API key must be pasted in before using the AI feature. The key is not saved in Git so that it stays safe.

---

## Live Dashboard (Looker Studio)

A public dashboard is hosted on Looker Studio. It has two pages:

**Page 1 — Daily Operations**
- Four top numbers: Total Flights, Overall Delay Rate, Delayed Flights, Airports Served
- Delay Rate by Day of the Week
- Delay Rate Through the Day (by hour)

**Page 2 — Airports and Shift Analysis**
- Top 10 Worst-Performing Origin Airports
- Delay Rate by Shift (morning, afternoon, night)

Anyone with the link can open the dashboard without signing in.

**Dashboard link:**
https://datastudio.google.com/reporting/70a38d28-6086-4813-9c0f-984fa1915681

---

## File Structure

```
FinalProject/
├── 01_schema.sql              — all 17 tables with named constraints
├── 02_seed_reference.sql      — starter data (roles, gates, staff)
├── 03_load_clean.sql          — external table and the cleaning procedure
├── 04_business_rules.sql      — jetturn_session and jetturn_core packages
├── 05_triggers.sql            — the seven triggers
├── 06_views_and_prediction.sql — views and the prediction model
├── jetturn_analysis.ipynb     — Jupyter notebook with charts and the AI
├── jetturn_app.py             — the Streamlit website
├── airlines_delay.csv         — the source data (94,097 flights)
├── ER_DIAGRAM.md              — the full entity relationship diagram
├── REPORT.md                  — the written project report
├── REPORT.pdf                 — the PDF version of the report
└── README.md                  — this file
```

---

## How to Run the Whole Project from Scratch

1. Install Oracle Database 21c XE and create a user called `jetturn`.

2. Place the data file at `C:\JetTurnData\airlines_delay.csv`.

3. Open SQL Developer and connect as the `jetturn` user.

4. Run the SQL scripts in order:
   - `01_schema.sql`
   - `02_seed_reference.sql`
   - `03_load_clean.sql` and then call `load_flights_clean;`
   - `04_business_rules.sql`
   - `05_triggers.sql`
   - `06_views_and_prediction.sql`

5. Install Anaconda and open Anaconda Prompt. In the project folder, run:
   ```
   pip install streamlit oracledb pandas matplotlib groq
   ```

6. Paste a real Groq API key into `jetturn_app.py` (and the notebook if using the AI).

7. Start the website:
   ```
   streamlit run jetturn_app.py
   ```

8. Sign in as any staff member using the demo password `pass123`.

---

## Key Results from the Data

- 94,097 flight rows loaded, 0 rejected
- Overall delay rate: 69.78%
- Best shift: Morning (43.27% on-time)
- Worst day: Wednesday (73.53% delayed)
- Best day: Saturday (63.70% delayed)
- Prediction accuracy: 71.73% (hour and day of week combined)

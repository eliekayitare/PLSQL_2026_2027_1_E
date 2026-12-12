# Rwanda Agricultural Post-Harvest Loss Management and Analysis System

**Author:** Kavumbagu Kenny David · **ID:** 28373 

The system loads the NISR Seasonal Agricultural Survey 2024 (Season B) into Oracle,
cleans and checks it with PL/SQL, shows where the harvest is lost, estimates the loss
of new harvest records with machine learning, answers questions through a read-only
Ask feature, and offers a Django website for farmers, extension officers and admins.

## Key findings

1. **Paddy rice is 91.5% of all post-harvest loss** (756,214 of 826,583 kg), from only
   195 farmer-crop records. Overall, 0.711% of the harvest is lost after harvest.
2. **Without rice, storage (23,287 kg) and processing (21,575 kg) lose the most food.**
   Another 19,444 kg is lost while harvesting, in the field.
3. **Without rice, Nyagatare loses the most kilograms (13,075 kg), but Ngororero loses
   the biggest share of its harvest (1.128%).**
4. **The survey data is of good quality:** 905 of 35,584 rows (2.5%) have no harvest
   data, 2,267 use a unit other than kg, and the only invalid values are 108 negative
   storage losses.
5. **Predicting a single farm's loss is hard:** all three models have R² below 0.15, and
   a simple crop-rate baseline has the lowest error (MAE 58.92 kg).

## Load results

| Rows read | Loaded | Rejected (kept with reason) | Loss records |
|---|---|---|---|
| 35,592 (35,584 survey + 8 test rows) | 32,304 | 3,288 | 30,335 |

## Screenshots

### Database and data load

| | |
|---|---|
| ![Tables and keys](evidence/01_tables_created.png) | 

### Analysis

| | |
|---|---|
| ![Loss by stage](eda/charts/q4_stages.png) | ![Top crops](eda/charts/q2_crops.png) |
| Without rice, storage loses the most | Top 10 crops by loss |
| ![Top districts](eda/charts/q3_districts.png) | ![Data quality](eda/charts/dq_rejects.png) |
| Top 10 districts by loss | Rows rejected by the load, by reason |


## Project structure

```
db.py                  connects Python to Oracle (passwords come from .env)
requirements.txt       Python libraries
.env.example           the settings needed, without passwords
sql/
  setup/               00_user.sql, 01_tables.sql, advisory_notes.sql
  etl/                 02_extract.sql ... 06_pipeline.sql
  features/            pkg_rules, pkg_users, pkg_prediction, pkg_records,
                       pkg_reports, views.sql, v_data_quality.sql
  triggers/            fn_app_user.sql, 6 triggers, check_triggers.sql
  security/            security_system.sql, security_grants.sql, web_support.sql
  tests/               tests.sql (19 tests)
       
eda/analysis.ipynb     charts and findings
prediction/prediction.ipynb   3 models vs a baseline; saves the best model
chatbot/chatbot.py     the Ask feature
web/                   the Django website (manage.py, phl_site/, portal/)
report/                ER diagram (er_diagram.md) and the final report
evidence/              screenshots of each step
```

## What you need

- Oracle Database 21c XE (pluggable database `XEPDB1`) and SQL Developer
- Python 3.11 or newer
- The NISR SAS 2024 Season B CSV in `data/raw/` (not in this repository)

## Setup

**1. Python environment** (from the project folder):

```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
```

**2. Settings:** copy `.env.example` to `.env` and fill in the passwords and a Django
secret key (`python -c "import secrets; print(secrets.token_urlsafe(50))"`).
Never commit `.env`.

**3. Database**, in SQL Developer, in this order:

| # | File | Run as |
|---|---|---|
| 1 | `sql/setup/00_user.sql` | SYSTEM |
| 2 | `sql/setup/01_tables.sql`, `advisory_notes.sql` | rwanda_phl_v2 |
| 3 | `sql/etl/02_extract.sql`, then import the CSV into `RAW_HARVEST` (Import Data, match by name) | rwanda_phl_v2 |
| 4 | `sql/etl/03_transform.sql` → `04_validate.sql` → `05_load.sql` → `06_pipeline.sql` | rwanda_phl_v2 |
| 5 | `sql/features/pkg_rules.sql` → `pkg_users.sql` | rwanda_phl_v2 |
| 6 | `sql/features/pkg_prediction.sql` → `pkg_records.sql` | rwanda_phl_v2 |
| 7 | `sql/triggers/fn_app_user.sql`, then the 6 trigger files, then `check_triggers.sql` | rwanda_phl_v2 |
| 8 | `sql/features/views.sql` → `v_data_quality.sql` → `pkg_reports.sql` | rwanda_phl_v2 |
| 9 | `sql/security/security_system.sql` | SYSTEM |
| 10 | `sql/security/security_grants.sql` → `web_support.sql` | rwanda_phl_v2 |
| 11 | `sql/tests/tests.sql` (expect 19 PASS) | rwanda_phl_v2 |

**4. Prediction:** open `prediction/prediction.ipynb` and run all cells. It saves the
scores in Oracle and `best_model.joblib` for the website.

## Run

```powershell
python chatbot\chatbot.py          # the Ask feature in the terminal
python web\manage.py runserver     # the website: http://127.0.0.1:8000
```

Website accounts: `admin`, `officer1`, `farmer1`, `farmer2` (passwords are set when
`pkg_users.sql` runs; they are stored only as salted hashes).

## Security in short

- Each part connects as its own Oracle user with the least rights it needs:
  the owner (`rwanda_phl_v2`), the website (`phl_web`: run 3 packages, read summaries)
  and the Ask feature (`phl_ai_reader`: read 6 summary views only).
- All business rules are enforced inside Oracle by PL/SQL packages and triggers.
- Passwords and keys live only in `.env`, which Git ignores.

## Data source

National Institute of Statistics of Rwanda (NISR), Seasonal Agricultural Survey 2024,
Season B. The raw file is not included in this repository.

# CineRate - movie rating and recommendation system

**Student:** BARAHIRA SHIMWA ORGAN  **ID:** 28993  **Course:** INSY 8311 - Database Development with PL/SQL
**Branch:** `28993_barahira_shimwa_organ_project`  **Database:** Oracle XE 21c (Docker), `XEPDB1`, SQL Developer
**Data:** MovieLens 100K (GroupLens, University of Minnesota): 100,000 ratings, 943 viewers, 1,682 movies. Public and free.

> **Status of this package.** The SQL was written without access to an Oracle database, so it has **not been compiled yet**.
> The Python (prediction, charts, SQL guard) was run on throw-away synthetic data and works.
> Run the scripts in order; after each one the script itself prints `USER_ERRORS` (expect "no rows selected").
> Fix what Oracle reports, and write the fix in "Challenges" below. Commit after every script that really runs.

## 1. What the system does
| Role | Can do |
|---|---|
| VIEWER | rate a movie, change a rating (3 times max), watchlist, top list, recommendations |
| CURATOR | add a movie, archive a movie |
| MODERATOR | also a viewer; reviews ratings held as suspicious |
| ADMIN | creates / locks accounts, runs the data load and the prediction load, reads the audit log |

## 2. Files (run in this order)
| Step | File | Run as | What it does |
|---|---|---|---|
| 0 | `sql/00_admin_setup.sql` | SYSTEM | users `CINERATE`, `AI_READER`, directory `ML_DIR` (passwords typed at the prompt) |
| 1 | `sql/01_schema.sql` | CINERATE | 16 tables, PK/FK/UNIQUE/CHECK, roles and permissions |
| 2 | `sql/02_staging_external.sql` | CINERATE | 5 external tables on the raw files, 3 text staging tables |
| 3 | `sql/03_errors_security_rules.sql` | CINERATE | `pkg_errors`, `pkg_security`, `pkg_rules` |
| 4 | `sql/04_etl_pkg_load.sql` | CINERATE | `pkg_load`: BULK COLLECT / FORALL / SAVE EXCEPTIONS, rejects with reasons |
| 5 | `sql/05_business_packages.sql` | CINERATE | `pkg_viewer`, `pkg_curator`, `pkg_moderator`, `pkg_admin`, `pkg_predictions` |
| 6 | `sql/06_triggers.sql` | CINERATE | 9 triggers |
| 7 | `sql/07_views_ai.sql` | CINERATE | 9 `v_ai_*` views, `SELECT` granted to `AI_READER` |
| 8 | `sql/08_menu_interface.sql` | CINERATE | interface Option B: `pkg_cinerate_menu` |
| - | **run the load now** (`EXEC pkg_load.run_load(1)`) | CINERATE | see demo step 5 |
| 9 | `sql/09_seed_demo_users.sql` | CINERATE | demo accounts (needs the viewers loaded) |
| - | `notebooks/01_eda_findings.ipynb`, `02_prediction.ipynb`, `03_ask_cinerate.ipynb` | Python | charts + findings, prediction, local AI |
| - | `sql/10_demo.sql` | CINERATE | the 14 demo steps, one at a time |
| - | `sql/99_reset.sql` | SYSTEM | deletes everything, to start again |

## 3. Setup
1. Download `ml-100k.zip` into `data/` (see `data/README.md`) and check the row counts.
2. Copy the files into the database container (find its name with `docker ps`):
```
docker cp data/ml-100k <container>:/opt/oracle/ml100k
docker exec -u root <container> chown -R oracle:oinstall /opt/oracle/ml100k
docker exec -u root <container> chmod -R a+rX /opt/oracle/ml100k
```
3. SQL Developer: connect as `SYSTEM` to `XEPDB1`, run script 00 (press F5). Then connect as `CINERATE` and run 01 to 08.
4. Run the load, then 09. If script 02 gives `KUP-01005` delete the `CHARACTERSET` line; `ORA-29913` / `KUP-04040` means the folder or the file permissions are wrong.
5. Python: `pip install -r requirements.txt`, copy `.env.example` to `.env`, fill the passwords, `set -a; source .env; set +a`, `jupyter notebook`.
   Run notebook 02 (prediction) before 01 question Q5/Q6 and before demo steps 11 and 12. For the AI notebook: `ollama pull llama3.2` and `ollama serve`.

## 4. Business rules
| Rule | Where it is enforced |
|---|---|
| R1 a rating is a whole number 1-5 | CHECK `ck_rating_value`; `pkg_viewer.check_rating_value` |
| R2 one rating per viewer and movie; at most 3 changes | `uq_ratings_viewer_movie`; `pkg_viewer`; `trg_rating_status` |
| R3 only an ACTIVE account whose role allows the action | `pkg_security.check_access` (every procedure) |
| R4 archived / unreleased movies cannot be rated | `pkg_viewer.rate_movie`; `trg_rating_block_invalid` |
| R5 a rating 2+ stars from the movie average (20+ ratings) is held PENDING_REVIEW and does not count | `pkg_rules.fn_classify_rating`; `trg_rating_status`, `trg_rating_alert` |
| R6 a movie is ranked only with 10+ ratings | `pkg_viewer.top_movies`; `pkg_rules.fn_rank_eligible` |
| R7 only a moderator decides, only on pending ratings, never on his or her own | `pkg_moderator.decide` |
| R8 a new movie needs a title, a sensible release year and known genres | `pkg_curator.add_movie` |

Numbers (2 stars, 3 edits, 20, 10) are constants in `pkg_rules`: demo step 14 changes one live.

## 5. Questions answered (notebook 01)
Q1 best movies (`v_ai_movie_stats`) - Q2 genres liked / watched (`v_ai_genre_stats`) - Q3 gender and age (`v_ai_demographics`, `v_ai_genre_demographics`)
- Q4 activity over time (`v_ai_weekly_activity`) - Q5 what to watch next (`v_ai_recommendations`) - Q6 prediction error and pending reviews (`v_ai_model_eval`, `v_ai_rating_status`).
The three findings are calculated in the last cell and saved to `notebooks/figures/findings.txt`. **Paste them here after you run it:**
- Finding 1: TODO
- Finding 2: TODO
- Finding 3: TODO

## 6. Prediction (notebook 02)
Predicts the rating a viewer will give to an unseen movie. Test on the future: oldest 80% of the ratings train, newest 20% test, same test for both methods.
`BASELINE_MEAN` (movie's training mean) against `ITEM_KNN` (item-based collaborative filtering). Results are stored through `pkg_predictions`; PL/SQL picks the lower RMSE (`choose_best`).
The system uses it in two places: `pkg_viewer.show_recommendations` and `trg_rating_prediction_gap` (alert when a rating is 2+ stars from the prediction).
Results: RMSE / MAE BASELINE_MEAN = TODO / TODO, ITEM_KNN = TODO / TODO. Method chosen: TODO.

## 7. Ask your system (notebook 03)
Local Ollama model -> one SELECT -> `ai_guard.py` -> Oracle as `AI_READER` (SELECT on `v_ai_*` only) -> answer from the rows. Layers of safety are listed at the top of the notebook.

## 8. Interface (Option B)
`EXEC pkg_cinerate_menu.help;` lists the actions. Each action prints `OK ...` or the `ORA-20xxx` message.

## 9. Load results (fill after the run)
Checked on the real files before the first run: `u.item` has 1682 rows of 24 fields, `u.data` 100,000 rows, all dates are `DD-Mon-YYYY` except one, no duplicate (viewer, movie) pair.
**Expected result of the first load:** movie 267 ("unknown", no release date) is rejected, and its 9 ratings are rejected as ORPHAN_REFERENCE. That gives 1,681 movies, 943 viewers, 99,991 ratings, and 10 rejected rows in total.
Actual rows read / loaded / rejected: TODO (must match the expected numbers; if not, explain the difference).
Demo step 5 then adds 6 deliberately bad rows to show every reject path.

## 10. Design decisions
- Staging tables hold everything as text, so a bad value can never stop the load; PL/SQL validates, FORALL ... SAVE EXCEPTIONS handles database-level failures row by row.
- The load switches the row triggers off (`pkg_security.set_bulk_load`) and recalculates all averages once, then writes one audit row for the run. Otherwise 100,000 inserts would write 100,000 audit rows.
- Denied attempts (wrong role, inactive account) are logged with an autonomous transaction, otherwise the failing call would roll the log back.
- The audit log cannot be changed (`trg_audit_immutable`).
- An edited rating is compared with the movie average that still includes the viewer's own old rating: a small known imprecision.
- Procedures never COMMIT, except the batch load.

## 11. Challenges and lessons (write in your own words)
TODO: what failed first, how you fixed it, what you learned.

## 12. Data credit
F. Maxwell Harper and Joseph A. Konstan, "The MovieLens Datasets: History and Context", ACM TiiS 5(4), 2015. Data from GroupLens Research, University of Minnesota.

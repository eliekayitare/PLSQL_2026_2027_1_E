# MedTrack: Medicine Availability and Dispensing Control

Final project, INSY 8311 Database Development with PL/SQL, AUC.
Student: Gisele Ihimbazwe (28390). Built with Oracle and PL/SQL, with a Python notebook for charts and the AI question feature.

## 1. The problem

Pharmacies and health facilities need to know:

- which medicines exist and which need a prescription or special permission,
- which medicines are blocked from dispensing,
- which stock is low, out of stock, expired or about to expire,
- which medicines have a shortage and need to be reordered.

MedTrack stores this in an Oracle database, enforces the rules in PL/SQL, and answers questions from the data.

## 2. Who uses it (roles)

| Role | What this person can do |
|---|---|
| ADMIN | Manage users (activate or deactivate accounts), view the dashboard and alerts |
| PHARMACY_STAFF | Dispense and receive stock in their own pharmacy, see their own stock alerts and shortage warnings |
| HEALTH_OFFICER | View the dashboard, stock alerts, shortage outlook and warnings |
| PATIENT | Search whether a medicine is available and whether it needs a prescription |

Every action checks the role inside PL/SQL. An inactive account cannot do anything.

## 3. Data

| Source | What it holds | Rows |
|---|---|---|
| FDA National Drug Code (NDC) directory, product file (`product.txt`) | Medicines, product type, DEA drug schedule, ingredients | 117,173 |
| FDA NDC directory, package file (`package.txt`) | Packages of each medicine | 220,004 |
| FDA Drug Shortages 2012-2026 (`fda_drug_shortages.csv`, built from the openFDA shortages API, `https://api.fda.gov/drug/shortages.json`) | Drugs in shortage, status, reason, dates | 1,622 |
| Rwanda Ministerial Order 1 of 2019, Annex II (list of narcotic drugs and categorisation) | Controlled substances and their schedule | 237 entries |

Links:

- FDA NDC directory page: [ADD THE LINK YOU DOWNLOADED FROM]
- Drug shortages dataset page (Kaggle): [ADD THE LINK]
- Licence of the shortage dataset: [ADD THE LICENCE NAME FROM SOURCE_LICENSE.md]
- Rwanda Order: https://rwandalii.org/akn/rw/act/mo/minister-of-health/2019/1/eng@2019-03-11

The files were downloaded in December 2026. They are large, so they are **not stored in this repository**. Download them from the links above and put them in the folder that the Oracle directory `data_dir` points to.

### Simulated data (stated honestly)

No public dataset shows how many tablets a pharmacy holds. So these are **sample data that I made up**:

- the 4 pharmacies, 2 suppliers and 5 users,
- all stock quantities, batches and expiry dates in `inventory` (every row has `is_simulated = 'Y'`),
- the test prescriptions.

The stock is built on **real medicines** from the FDA data. Medicine facts, packages and shortages are real.

## 4. Database design

18 tables, plus 3 external tables that read the raw files.

| Group | Tables |
|---|---|
| Medicines | `categories`, `medicines`, `medicine_packages` |
| Rules | `rw_controlled_substances`, `substance_aliases` |
| Shortages | `shortage_records`, `shortage_forecast` |
| Pharmacy work | `pharmacies`, `suppliers`, `inventory`, `stock_movements`, `prescriptions`, `reorders` |
| Users | `roles`, `app_users` |
| Cleaning and history | `rejected_records`, `etl_run_log`, `audit_history` |
| Raw files (external tables) | `stg_product_ext`, `stg_package_ext`, `stg_shortage_ext` |

All tables have primary keys. Related tables are joined with foreign keys. Constraints include NOT NULL, UNIQUE and CHECK (for example: stock cannot be negative, dispensing type must be one of four values, an end date cannot be before a start date).

Views (used for reports, the patient search and the AI feature): `v_public_availability`, `v_stock_alerts`, `v_dashboard`, `v_monthly_postings`, `v_forecast_backtest`, `v_shortage_outlook`, `v_stock_shortage_warnings`, `v_shortage_by_reason`.

## 5. How the raw data was cleaned

1. Each raw file is read by an **external table** (everything is plain text, nothing is rejected at this stage).
2. I **profiled** the data to find problems (`03_profiling.sql`).
3. A PL/SQL package checks every row. Good rows go into the clean tables. Bad rows go to `rejected_records` **with the reason**. Nothing is deleted. The loaders use a cursor, `BULK COLLECT ... LIMIT` and `FORALL`.
4. Totals are written to `etl_run_log`.

| Source | Read | Loaded | Rejected | Reasons |
|---|---|---|---|---|
| Products | 117,173 | 117,173 | 0 | none found |
| Packages | 220,004 | 219,961 | 43 | 39 packages with no matching product, 4 repeated package codes |
| Shortages | 1,622 | 1,622 | 0 | none found (1,329 are linked to a medicine in my database) |

What I checked and decided:

| Check | Result | Decision |
|---|---|---|
| Repeated product id | none | nothing to do |
| Missing product code, name or start date | none | nothing to do |
| Dates stored as text `YYYYMMDD` | all valid | converted to real dates |
| End date before start date | none | rows with this would be rejected |
| Package without a product | 39 | rejected, kept with the reason |
| Repeated package code | 4 | first one kept, the others rejected |
| Matching ingredient names by "contains" text | wrongly matched APOMORPHINE, ESKETAMINE and PENTOBARBITAL (3,757 products) | match **whole words only** (3,307 products) |
| US and Rwandan names for the same drug | 291 products use DEXTROAMPHETAMINE or LEVOAMPHETAMINE | small `substance_aliases` table maps them to the names in the Rwanda Order |

## 6. How each medicine is classified

Every medicine gets one of four classes: `OTC`, `PRESCRIPTION`, `SPECIAL_AUTH` (special authorization) or `PROHIBITED`. The rule that decided it is saved in `dispensing_reason`.

1. If an ingredient is a **narcotic or psychotropic substance in Rwanda's Ministerial Order 1 of 2019** (whole-word match, or alias), the medicine is `SPECIAL_AUTH`. The Order says these can only be used on a written prescription (Article 7).
   If the Order's category is "very severe" **and** the FDA data gives no US medical drug schedule, the medicine is `PROHIBITED`. This is **my design decision**. The Order itself does not say "banned from sale".
2. Otherwise, if it has a US DEA schedule, it is `PRESCRIPTION`.
3. Otherwise, an FDA "human OTC drug" is `OTC`, and everything else is `PRESCRIPTION`.

Result: OTC 57,199, PRESCRIPTION 56,606, SPECIAL_AUTH 3,368, PROHIBITED 0.

**A mistake the system made, and how I fixed it.** One product ("Tattoo numbing cream") was first marked PROHIBITED because its ingredients include *cannabis sativa seed oil*, and the whole word CANNABIS is in the Order. The Order names the cannabis plant and resin, not seed oil. I reviewed it and changed it to OTC with a written reason. The change was recorded in `audit_history` by a trigger. Whether this is legal in Rwanda should be confirmed with Rwanda FDA. The script `18_demo_prohibited.sql` still shows the block working, by marking the product PROHIBITED for a moment and rolling the change back.

**Another finding:** 56 products that the FDA data calls "human OTC drug" contain a substance in Rwanda's Order, for example codeine cough syrups. The system moves them to `SPECIAL_AUTH`. The US data and the Rwandan Order do not agree here.

## 7. Business rules (all in PL/SQL, package `pkg_dispensing`)

| # | Rule | Error code |
|---|---|---|
| 1 | The user must exist | -20101 |
| 2 | The account must be active | -20102 |
| 3 | The role must be allowed (only PHARMACY_STAFF can dispense or receive stock) | -20103 |
| 4 | A PROHIBITED medicine cannot be dispensed | -20104 |
| 5 | A PRESCRIPTION or SPECIAL_AUTH medicine needs a valid, unused prescription for that medicine | -20105 |
| 6 | An expired batch cannot be dispensed | -20106 |
| 7 | You cannot dispense more than the stock on hand | -20107 |
| 8 | The stock row must exist | -20108 |
| 9 | Staff can only work in their own pharmacy | -20109 |
| 10 | The quantity must be above zero | -20110 |
| 11 | A user status must be ACTIVE or INACTIVE | -20111 |

Each rule is a named exception with a clear message. Every blocked attempt is saved in `audit_history` with the action `BLOCKED` (written in its own transaction, so the record stays even after the action is cancelled). `15_test_rules.sql` tests 13 situations: 4 should work and 9 should be blocked.

## 8. Triggers (automatic actions)

| Trigger | What it does |
|---|---|
| `trg_inv_status` | Sets the stock status (AVAILABLE, LOW, OUT) and the update time whenever a quantity changes |
| `trg_inv_reorder` | Creates a PENDING reorder when stock falls to the minimum level |
| `trg_mv_guard` | Blocks a bad stock movement even if someone inserts it directly in SQL (inactive user, expired batch, too large a quantity) |
| `trg_mv_apply` | Updates the quantity on hand when a stock movement is saved |
| `trg_med_audit` | Records every change to a medicine's dispensing class in `audit_history` |

## 9. Easy way to use the system (a PL/SQL package)

The package `pkg_medtrack_ui` prints clear results with `DBMS_OUTPUT`. Each procedure checks the user's role first.

```sql
SET SERVEROUTPUT ON
EXEC pkg_medtrack_ui.dashboard('officer1');
EXEC pkg_medtrack_ui.stock_alerts('staff1');
EXEC pkg_medtrack_ui.find_medicine('patient1', 'Xanax');
EXEC pkg_medtrack_ui.shortage_outlook('officer1');
EXEC pkg_medtrack_ui.shortage_warnings('staff1');
```

`24_test_ui.sql` runs 9 situations: 5 allowed and 4 blocked (a patient asking for the dashboard, an inactive account, an unknown user, and a search that is too short).

## 10. Charts, findings and prediction

The notebook `notebook/medtrack_analysis.ipynb` draws four charts (saved in `notebook/charts`).

### Three findings

1. **Almost every linked shortage is a controlled medicine.** Of the 1,329 shortage records linked to my medicines, 1,058 (80%) are PRESCRIPTION and 266 (20%) are SPECIAL_AUTH. Only 5 are OTC.
2. **Discontinuation is the main reason that is given.** 471 records (29%) say discontinuation or business reasons. Only 22 (1.4%) say manufacturing or quality problems. But 783 records (48%) give no reason at all.
3. **Shortages are concentrated.** Anesthesia (252 records) and Psychiatry (239) lead, then Cardiovascular (144). The drug with most records is lisdexamfetamine (90). These are package records, so a drug sold in many pack sizes counts more.

### Prediction: how many new drugs will be posted as in shortage each month

- Data: the months July 2025 to June 2026 (12 months). Earlier months are almost empty because the FDA file is a snapshot of what is listed today, and July 2026 is not complete.
- I hid the last 3 months, predicted them with two methods, and measured the average error (MAE):

| Method | MAE |
|---|---|
| Moving average of the last 3 months | **2.67** |
| Linear regression | 5.09 |

- The moving average was better, so it is used. It predicts about **14.7 new drugs per month** for July to September 2026, compared with a 12-month average of 15.3, so the outlook is NORMAL. A forecast above 125% of the average would be HIGH, and below 75% would be LOW (my own choice of limits).
- The forecast is used in the system: the view `v_shortage_outlook` and the procedure `pkg_medtrack_ui.shortage_outlook`, and `v_stock_shortage_warnings` shows stocked medicines that have a current FDA shortage ("REORDER NOW" or "WATCH").

## 11. Ask your system (AI)

A user types a question in normal words. The AI answers using only data from the database.

How it works:

1. The AI (Gemini, model `gemini-3.5-flash-lite`, used on 10 December 2026) only **chooses one topic** from a fixed list of six. It never writes SQL.
2. Python runs the **fixed SELECT** for that topic. It connects as the user `medtrack_ai`, which can **only read a few views**. Oracle refuses anything else (reading raw tables or changing data both fail with ORA-00942).
3. The AI then writes the answer **using only the rows it was given**. The notebook prints those rows, so you can check that nothing was invented.
4. If no topic fits (for example "Delete all the stock records" or a football question), the answer is "I don't have that information in the system."

What the AI receives: the question and the rows from one view. The Gemini key and the database password are read from environment variables and are not stored in the files.

### Five questions the system answers

1. Which medicines are out of stock or running low?
2. Is a named medicine available, and does it need a prescription?
3. Which batches are expired or about to expire?
4. Which stocked medicines have a current FDA shortage and need reordering?
5. How many new drug shortages should we expect in the coming months?

## 12. Limits (what this project does not do)

- Stock, pharmacies and users are **simulated**. The real part is the medicine, package and shortage data.
- The shortage file is a **snapshot**. Only 25 of its 1,622 records are resolved, so it cannot show how long shortages last, and old years look emptier than they were.
- The prediction uses 12 months and a test of only 3 months, so it is a modest estimate.
- The US data (DEA schedules, FDA product types) and Rwanda's rules differ. Only Rwanda's Annex II list is used for the Rwandan rule. I did not use any rule that I could not find in an official document.
- The AI feature has no user login. It reads views that contain public FDA data and simulated stock, so it should not be used with real patient data.
- The 3 AI free-tier limits and model names change often, so the model name may need to be updated.

## 13. Files in this repository

| File | What it does |
|---|---|
| `sql/01_tables.sql` | First tables (categories, medicines, pharmacies) |
| `sql/02_staging.sql` | External tables for the FDA product and package files |
| `sql/03_profiling.sql` | Queries that find problems in the raw data |
| `sql/04_rules.sql` | Rwanda controlled substances table and its 237 rows |
| `sql/05_matching.sql` | Whole-word matching checks and the alias table |
| `sql/06_cleaning_tables.sql` | `rejected_records` and `etl_run_log` |
| `sql/07_core_tables.sql` | Clean `medicines` and `medicine_packages` |
| `sql/08_categories_load.sql` | Loads categories from the FDA product types |
| `sql/09_load_products.sql` | Product loader (`pkg_medicine_load`) |
| `sql/10_load_packages.sql` | Package loader (`pkg_package_load`) |
| `sql/11_more_tables.sql` | Roles, users, suppliers, inventory, stock movements, prescriptions, reorders, audit |
| `sql/12_seed_data.sql` | Sample roles, pharmacies, suppliers and users |
| `sql/13_inventory_seed.sql` | Simulated stock on real medicines |
| `sql/14_business_rules.sql` | Dispensing package, access checks, exceptions and 5 triggers |
| `sql/15_test_rules.sql` | Tests of 13 situations |
| `sql/16_views.sql` | Patient, alert and dashboard views |
| `sql/17_manual_review.sql` | Correction of the false PROHIBITED product |
| `sql/18_demo_prohibited.sql` | Demo of the prohibited block (rolled back) |
| `sql/19_staging_shortages.sql` | External table for the shortage file |
| `sql/20_load_shortages.sql` | `shortage_records` and its loader |
| `sql/21_analytics.sql` | Analysis queries behind the findings |
| `sql/22_forecast.sql` | Forecast, backtest and warning views |
| `sql/23_ui_package.sql` | `pkg_medtrack_ui` (the easy way to use the system) |
| `sql/24_test_ui.sql` | Tests of the interface package |
| `sql/25_ai_readonly.sql` | Grants for the read-only AI user |
| `notebook/medtrack_analysis.ipynb` | Charts and "ask your system" |
| `notebook/charts/` | Saved chart images |

## 14. How to run it

1. In Oracle (as an admin such as `system`), create the project user and the directory for the raw files. Use your own password and your own folder:
   ```sql
   CREATE USER medtrack IDENTIFIED BY "<your password>";
   GRANT CONNECT, RESOURCE, CREATE VIEW, CREATE TRIGGER, CREATE PROCEDURE TO medtrack;
   ALTER USER medtrack QUOTA UNLIMITED ON USERS;
   CREATE OR REPLACE DIRECTORY data_dir AS '<folder with the raw files>';
   GRANT READ, WRITE ON DIRECTORY data_dir TO medtrack;
   ```
2. Put `product.txt`, `package.txt` and `fda_drug_shortages.csv` in that folder.
3. Connect as `medtrack` and run the scripts in `sql/` in number order. Files 09, 10 and 20 each create a loader package, and after creating it you load the data with:
   ```sql
   EXEC pkg_medicine_load.load_products;   -- about 10 minutes (it matches ingredients)
   EXEC pkg_package_load.load_packages;
   EXEC pkg_shortage_load.load_shortages;
   EXEC refresh_forecast;
   ```
4. Create the read-only AI user as an admin (`CREATE USER medtrack_ai ...; GRANT CREATE SESSION TO medtrack_ai;`), then run `25_ai_readonly.sql`.
5. For the notebook: install Python, then `pip install oracledb pandas matplotlib numpy google-genai jupyter`. Set the environment variables `MEDTRACK_AI_PASSWORD` and `GEMINI_API_KEY` (never store them in a file), open the notebook in VS Code or Jupyter and run the cells.


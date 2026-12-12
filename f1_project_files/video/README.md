# Demo video

FIA Motorsport Circuit Safety and Vehicle Reliability Auditing System. INSY 8311 PL/SQL Final Project. Student: Buregeya Teta Samuella, AUCA ID 28288, Group E.

**Watch the video:** <https://drive.google.com/file/d/1xoGMRHGpBweCQSbU9SGhd1GZXoEw1udf/view?usp=drive_link>

| | |
|---|---|
| File name | `28288_Buregeya_Teta_Samuella_Demo.mp4` |
| Length | 4 minutes 58 seconds (the limit is 5 minutes) |
| Format | MP4, 1920 x 1080, 60 frames per second, with the voice of the presenter and her camera in the top right corner |
| Where it is stored | Google Drive (link above), and the same file (52 MB) in this folder: `28288_Buregeya_Teta_Samuella_Demo.mp4`. |

The video has 10 parts. A title card of 0.4 seconds shows the name of each part before it starts.

## What each part shows

The time is the moment the title card of the part appears.

| # | Time | Part | What is on screen | Repository files |
|---|---|---|---|---|
| 1 | 0:00 | Introduction | The website, the Kaggle dataset page it uses (Formula 1 World Championship, 1950 to 2026), then the Git commit history of the project in VS Code. | `README.md` |
| 2 | 0:37 | Database design | The entity relationship diagram of the 18 tables. | `docs/erd.png` |
| 3 | 0:52 | Loading the data | SQL Developer. A live reload of the pit stops through `pkg_data_load`. The output shows the rows staged, loaded and rejected, and the reason for each rejected row (rule iv). The script ends with ROLLBACK, so the data stays as it was. | `sql/26_demo_checks.sql`, `sql/06_pkg_data_load.sql` |
| 4 | 1:18 | Business rules | SQL Developer. The test script runs 7 test cases for rules iii and iv and for access. Each result is ACCEPTED or the ORA error that the database raised. It ends with ROLLBACK and the row counts 26313 (race results) and 13020 (pit stops), unchanged. | `sql/10b_test_rules.sql`, `sql/10_pkg_rules.sql` |
| 5 | 1:53 | Triggers | SQL Developer. Rules v and vi are tested on the real data. Before: 0 alerts, 0 notices, 0 high-risk circuits. After: 5 alerts, 545 notices, 3 high-risk circuits. The top alerts are listed, then ROLLBACK brings the counts back to 0. Then the list of triggers with their status. | `sql/12_test_triggers_v_vi.sql`, `sql/11_triggers_rules_v_vi.sql`, `sql/26_demo_checks.sql` |
| 6 | 2:33 | The website | The Overview tab as `fia_director`: 78 circuits, 0 flagged HIGH_RISK, 78 approved, 0 suspended, 9 HIGH warnings for 2023. The circuit ranking by collision rate (Long Beach first, 21.6) and the table of mechanical failures by constructor. | `web/` |
| 7 | 2:51 | Access control | The Actions tab as `insp_paul`, an inactive inspector. The Circuit risk report is refused with `[ERROR] ORA-20011: Access denied: the account insp_paul is inactive and cannot perform any action.` The refusal comes from the database, not from the website. | `sql/08_pkg_security.sql`, `sql/22_pkg_ui.sql` |
| 8 | 3:09 | Change history | The Actions tab as `fia_director`. The Change history report prints the history written by the audit triggers: when, who, what and which record. | `sql/13_audit_triggers.sql` |
| 9 | 3:28 | Charts and findings | The Charts tab, from Q i to Q v: collision rate by circuit, mechanical failure rate by constructor and by season, speed and altitude against retirement rate, retirement rate by era, and the two prediction methods with the highest predicted failure probability for 2023. | `docs/charts/`, `notebooks/analysis.ipynb`, `notebooks/prediction.ipynb` |
| 10 | 4:14 | Ask your system | The Questions? panel of the website, which reads only through the read-only user `ai_reader`. A question is answered with a table, its source view and a caveat. A request to delete data is refused ("I can only read data. I cannot change, delete or add anything."). A question outside the data gets "I cannot answer that from the data I am allowed to read" with the list of topics it can answer. | `web/ask_engine.py`, `sql/25_ai_views.sql`, `notebooks/ask_system.ipynb` |

The video ends at 4:58.

## Accounts used in the video

| User | Role | Used in |
|---|---|---|
| `fia_director` | FIA_ADMIN | parts 6, 8 and 10 |
| `insp_paul` | TRACK_INSPECTOR, account inactive | parts 1 and 7 |

Passwords are not stored in the repository. The website asks for the database passwords when it starts (see section 7a of the main `README.md`).

## Where to read more

- What the system does and how it is built: `README.md` in the main folder.
- The short report with the findings: `docs/28288_Buregeya_Teta_Samuella_Report.pdf`. It also has the link to this video.
- How to run the SQL files, the notebooks and the website: section 9 of `README.md`.

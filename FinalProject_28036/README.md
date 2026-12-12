# Smart Social Media Engagement Pattern Analysis and Prediction System

**INSY 8311 Database Development with PL/SQL, final project (2026–2027/1)**  
**Student** — ISIMBI KABERA Ghislaine, ID 28036, AUCA  
**Instructor** — Elie Kayitare  
**Branch** — `28036_ghislaine_isimbi_finalproject`

[One-page project proposal](docs/28036_Final_Project_Proposal.pdf) · [Final report and test screenshots](docs/28036_isimbi_ghislaine_Final_Project_Report.pdf)

## 1. Title and problem

Social media teams need to decide which content to publish and when to publish it. Raw interaction counts make it difficult to compare thousands of posts, see how engagement changes over time, and judge whether a pattern is worth investigating.

This project uses Oracle PL/SQL to clean historical AI-related tweets and compare engagement by tweet, hashtag, date, hour and language. Analysts can test two methods for estimating next-day engagement. Marketing managers can use a Flask dashboard to review the findings and see when a low-engagement alert is raised.

## 2. Users and roles

| Role | Oracle login used in the demo | What the role can do |
| --- | --- | --- |
| Administrator | `SOCIAL_28036` | Stage and approve imports, clean batches, load hashtag links, manage user access, review rejections and view audit history. |
| Social Media Analyst | `SOCIAL_ANALYST_28036` | View reports and charts, compare forecast methods, generate forecasts and ask questions about report data. |
| Marketing Manager | `SOCIAL_MANAGER_28036` | View reports, compare methods, read saved forecasts and alerts, and ask questions about report data. |

The website connects as the signed-in Oracle user. PL/SQL checks the caller's `SESSION_USER`, application role and active status each time a protected action runs. The manager could read a forecast but received `ORA-20011` when trying to generate one. After deactivation, the same manager was blocked from viewing reports with `ORA-20010` until access was restored.

## 3. Real data

**Source** — The public *AI-Related Tweets* CSV from [Harvard Dataverse](https://doi.org/10.7910/DVN/NHLEJL). The [dataset paper](https://pmc.ncbi.nlm.nih.gov/articles/PMC12361611/) describes 893,076 curated tweets in the public release. This project uses **19,997 parsed CSV records** covering **January 26–31, 2017** in the source clock time (EST).

The CSV includes tweet ID, posting time, text, language, likes, replies, retweets and hashtags. The importer first preserves the source values in `TWEET_STAGING`. `CLEAN_IMPORT` validates the records and keeps each rejection reason in `IMPORT_REJECTIONS`, linked to the original staged row.

| Batch 1 outcome | Rows |
| --- | ---: |
| Staged | 19,997 |
| Loaded | 19,976 |
| Missing or invalid tweet ID | 20 |
| Duplicate tweet ID | 1 |
| Total rejected | 21 |

Oracle and the website both reported batch 1 as `PROCESSED`. The sample CSV is excluded by `.gitignore`. For a fresh import, place your copy at `import_data/tweets_ai_sample.csv`. Exact counts and findings require the same project sample.

## 4. Business rules

| # | Rule | PL/SQL or database enforcement | Result when blocked |
| --- | --- | --- | --- |
| R1 | Tweet IDs must be present and valid. | `CLEAN_IMPORT` checks the identifier before insertion. | The raw row is preserved with a rejection reason. |
| R2 | A tweet ID may appear only once in the clean table. | `CLEAN_IMPORT` handles duplicate keys on `TWEETS`. | The duplicate is preserved as a rejection. |
| R3 | Posting time must be valid. | `CLEAN_IMPORT` validates the timestamp format. | The raw row is preserved with a rejection reason. |
| R4 | Likes, retweets and replies must be nonnegative whole numbers. | PL/SQL validates each count, and table constraints protect clean rows. | Invalid rows are rejected with the reason recorded. |
| R5 | Import decisions and account changes require an active administrator. | `ADMIN_PKG` and the import procedures check access in Oracle. | An inactive or unauthorized account receives an application error. |
| R6 | A batch must be approved before cleaning. | `CLEAN_IMPORT` checks batch status. The status trigger enforces the allowed transitions. | `ORA-20012` for cleaning a batch outside the approved state, or `ORA-20020` for a forbidden transition. |
| R7 | Only analysts can generate forecasts. Managers have reporting access and no source-data write grants. | `REPORT_PKG` checks the caller's role. Oracle grants define package access. | `ORA-20011` if a manager tries to generate a forecast. |
| R8 | Engagement uses the same formula for every clean tweet. | The `TWEETS.ENGAGEMENT_SCORE` generated column adds likes, retweets and replies. | Oracle computes the score from stored counts. |
| R9 | A prediction below 5 interactions per tweet creates a warning. | `TRG_LOW_ENGAGEMENT_ALERT` runs when a forecast is inserted. | A low-engagement alert is associated with the saved forecast. |

## 5. Questions the system answers

| # | Question | Finding from the project sample |
| --- | --- | --- |
| Q1 | Which tweet received the most engagement? | Tweet `825125888836694016` led with **2,309 interactions**. |
| Q2 | Which hashtag had the most combined likes and retweets? | **#artificialintelligence** led with **21,248** across **6,113 tweets**. |
| Q3 | Which date and hour had the highest average? | **January 27 at 18:00 EST** averaged **19.61** interactions across **153 tweets**. |
| Q4 | Which language group had the highest average? | Romanian (`ro`) averaged **12.51** across **41 tweets**. Group sizes should be considered when comparing averages. |
| Q5 | How did daily engagement change? | It rose from **0.87** on January 26 to a peak of **2.56** on January 29, then fell to **2.10** on January 31. |
| Q6 | What does the system predict for the day after the sample? | **2.10 interactions per tweet** for **February 1, 2017**, which triggered a low-engagement alert. |

These findings describe the historical sample. They can identify posts worth examining and do not establish that a hashtag or posting time caused higher engagement.

## 6. Scope

- **Data import and cleaning** — stage the CSV, approve the batch, load valid tweets, preserve rejections and link hashtags.
- **Analysis and monitoring** — rank tweets and hashtags, compare posting times and languages, chart the daily trend, and retain audit history.
- **Prediction** — compare two methods, save an analyst-generated estimate and create an alert when the estimate is below the threshold.
- **Ask the data** — use a local Ollama model to select a fact from the Oracle report results. If the question falls outside those facts, the website can say that the available sources do not answer it.
- **Interface** — **Option A**, a local Flask website calling Oracle PL/SQL packages. Oracle applies the business rules and the website displays the errors.

The scope is historical engagement analysis. Live collection from X, follower analysis and predictions beyond the historical sample demonstration are outside the project.

## 7. Design

The `SOCIAL_28036` schema owns **12 tables** with primary keys. Foreign keys connect imports to raw records, tweets to languages and hashtags, and forecasts to alerts.

| Group | Tables |
| --- | --- |
| Access | `APP_ROLES`, `APP_USERS` |
| Imports and rejections | `IMPORT_BATCHES`, `TWEET_STAGING`, `IMPORT_REJECTIONS` |
| Tweets and reference data | `TWEETS`, `LANGUAGES`, `HASHTAGS`, `TWEET_HASHTAGS` |
| Forecasting | `ENGAGEMENT_FORECASTS`, `FORECAST_ALERTS` |
| History | `AUDIT_LOG` |

| Automatic action | Trigger |
| --- | --- |
| Rejects a forbidden status transition | `TRG_BATCH_STATUS` |
| Records the approval timestamp | `TRG_BATCH_APPROVAL_TIME` |
| Keeps the staged-row count in sync | `TRG_STAGED_ROW_COUNT` |
| Creates an alert for a low forecast | `TRG_LOW_ENGAGEMENT_ALERT` |

`ADMIN_PKG` handles administration and `REPORT_PKG` handles analysis. `CLEAN_IMPORT` uses a cursor with `BULK COLLECT ... LIMIT 500` and `FORALL` to insert rejection entries in groups. Functions handle checks such as user role and count validation. Procedures use `RAISE_APPLICATION_ERROR` for clear errors, and the demo scripts use named exceptions to verify specific failures. The audit log records who acted, when it happened and what changed, including the manager's deactivation and reactivation.

## 8. Prediction

Both methods predict the daily mean of likes, retweets and replies per tweet. They were evaluated on **January 29–31, 2017**, using only earlier days for each estimate.

| Method | How it works | Mean absolute error (MAE) |
| --- | --- | ---: |
| Previous-day average | Uses the previous day's mean. | **0.2679** |
| Three-day moving average | Uses the mean of the three preceding daily means. | 0.3804 |

The previous-day method had the smaller error and generated the estimate of **2.10** for February 1, 2017. The analyst saved **Forecast 4** from the website. It appeared with the alert that the prediction was below **5 interactions per tweet**. The comparison covers only three test days.

## 9. How to install and run

### One-click launch on Windows

1. Double-click [START_APP.bat](launcher/START_APP.bat). It reuses the existing Python environment, checks Oracle XE and Ollama, then opens <http://127.0.0.1:5001/login>. Enter your project Oracle credentials in the browser.
2. For subsequent starts, double-click **Social Engagement** on your desktop. Starting from the batch file refreshes the shortcut if the project moves.
3. Double-click [STOP_APP.bat](launcher/STOP_APP.bat) to stop launcher-managed Flask and Ollama processes. Oracle and any Ollama server that was already running stay available.

| Startup message | What to check |
| --- | --- |
| Port 5001 is in use | Close the program using that port if you intend to replace it, then retry. |
| Oracle is unavailable | Check that `OracleServiceXE` and its listener are running and `XEPDB1` is open. Windows may require administrator access to start services. The default DSN is `localhost:1521/XEPDB1`. For a custom DSN that the listener check cannot verify, run `launcher\START_APP.bat --verify-login` in a terminal and enter your password at the hidden prompt. |
| Ollama or the model is missing | Open your installed Ollama app. If the model is missing, run `ollama pull llama3.2:1b`. |
| Python or project dependencies are missing | Check the existing `.venv` in the project or workspace. Use the website setup below if you need an environment. |
| Flask or Ollama did not become ready | Check `launcher/.launcher/flask.log` or `launcher/.launcher/ollama.log`. Git ignores this directory and its launcher state. |

### Oracle setup

- **Existing project database** — Open [`sql/13_upgrade_website.sql`](sql/13_upgrade_website.sql) in SQL Developer using the `SOCIAL_28036` connection to `XEPDB1`. Press **F5** to update the packages while retaining the loaded data. Review compilation errors, if any.
- **Fresh project database** — Use a SYSTEM connection to `XEPDB1` to create the three logins below. Replace example passwords locally. Then open [`sql/install.sql`](sql/install.sql) as `SOCIAL_28036` and press **F5**.

```sql
CREATE USER social_28036 IDENTIFIED BY "REPLACE_OWNER_PASSWORD";
GRANT CREATE SESSION, CREATE TABLE, CREATE PROCEDURE, CREATE TRIGGER TO social_28036;
ALTER USER social_28036 QUOTA UNLIMITED ON USERS;

CREATE USER social_analyst_28036 IDENTIFIED BY "REPLACE_ANALYST_PASSWORD";
GRANT CREATE SESSION TO social_analyst_28036;

CREATE USER social_manager_28036 IDENTIFIED BY "REPLACE_MANAGER_PASSWORD";
GRANT CREATE SESSION TO social_manager_28036;
```

### Website setup

In PowerShell, inside the `FinalProject_28036` folder:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe -m web.app
```

Open <http://127.0.0.1:5001/login>. Set the `SOCIAL_ORACLE_DSN` environment variable before starting Flask if your Oracle address differs from `localhost:1521/XEPDB1`.

1. Sign in with a project Oracle account. For a fresh import, sign in as administrator, select **Stage sample CSV**, note the batch ID, then **Approve**, **Clean** and **Load hashtags** in that order. If batch 1 is already loaded, use **Import totals** to verify it.
2. Sign in as analyst to **Compare methods** and **Generate forecast**. Open **Reports → Saved forecasts and alerts** to verify the prediction and alert.
3. To use **Ask the data**, start Ollama locally and run `ollama pull llama3.2:1b` if needed. The prompt in [`web/ask_data.py`](web/ask_data.py) asks the model to choose a fact ID or return `NONE`. Try “Which day had the highest average engagement?” The answer should cite the Daily engagement report.
4. Use [`sql/14_demo_owner.sql`](sql/14_demo_owner.sql) to demonstrate the import triggers and [`sql/15_demo_access.sql`](sql/15_demo_access.sql) to test role and inactive-account checks. Follow [the demo guide](docs/Demo_and_Final_Push.md) for the presentation sequence.

For the final submission, push only to the personal final-project branch before the lecturer's deadline. The handout gives different proposal-branch directions in the general instructions and Step 1. Confirm with the lecturer which applies to the proposal.

## 10. Repository layout

| Folder or file | Contents |
| --- | --- |
| `sql/` | Tables, staging workflow, PL/SQL packages, triggers, grants, and demo scripts. |
| `import_data/` | Python staging helper and CLI. Place the sample CSV here for a fresh load. |
| `analysis/` | Chart exports, source CSV summaries and notebooks. |
| `web/` | Flask application, Ollama prompt, page templates and styling. |
| `docs/` | One-page PDF proposal, final report and demo guide. |
| `requirements.txt` | Python dependencies for Flask and the Oracle driver. |

## 11. Screenshots

The [final report](docs/28036_isimbi_ghislaine_Final_Project_Report.pdf) includes live screenshots of SQL Developer and the website. It shows the import totals and rejection counts, manager restrictions, trigger tests, forecast, the Ollama responses and the Oracle error displayed on the website.

**Daily average engagement**

![Daily engagement for January 26–31, 2017](analysis/daily_engagement.png)

**Top hashtags by combined likes and retweets**

![Top five hashtags ranked by likes and retweets](analysis/top_hashtags.png)

`THE FOLLOWING IS THE LINK TO THE PROJECT DEMO`

https://docs.google.com/videos/d/16n_GdzBZuEQPADSFhuu97tjq8qsZrIbCI8p1RGP0taw/play?usp=sharing


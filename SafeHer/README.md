# SafeHer

PL/SQL final project by **Munyemana Umuhoza Delice Christella** (ID: 28208)

## The problem
Many women who face violence do not ask for help. SafeHer lets a survivor, or a trusted person, report a case. The case is followed step by step, and the rules live inside Oracle so nobody can skip them.

## Main ideas
- A case gets a **case code**, not the survivor's name.
- Each report gets a **risk score**. 70 or more is urgent and creates an alert.
- Cases follow the steps in order.
- Sharing a case needs **consent** (urgent cases have their own rule).
- Every action checks the user's account and role. Changes and denied actions are logged.

## Roles
| Role | What they do in the demo |
|---|---|
| Admin | Runs the late-task check |
| Reporter | Submits reports, gives and withdraws consent |
| Counsellor | Can submit, assesses, does the safety check, offers support, refers |
| Health worker | Records medical care |
| Investigator | Opens investigations and closes cases |
| Analyst | Cannot submit reports |

## Business rules
- Only active users with the right role can act.
- Steps cannot be skipped (for example, no referral before assessment).
- A normal case needs consent before referral. An urgent case does not.
- Investigation needs the safety checklist, and a normal case also needs police consent.
- A risk score of 70 or more creates an urgent alert and a 2-hour task.
- Withdrawing consent creates an alert.

## Data
World Bank data: 20,861 raw lines, 5,373 clean values, 5 rejected rows. Bad rows are kept with a reason.

## How to run
1. Put the CSV file in the folder used by `00_setup_directory.sql`.
2. Run scripts `00` to `16` in `sql/` in number order. Run the prediction notebook before scripts `15` and `16`.
3. Run `17a_ai_user.sql` as SYSTEM (choose your own password), then `17b_ai_view_grants.sql` as SAFEHER.
4. Run the notebooks in `notebook/`: analysis, prediction, then AI (needs Ollama with `qwen2.5-coder:3b`).

The interface is the PL/SQL package `safeher_case_pkg`, with clear `OK` and error messages.

## Demo with screenshots

### Own branch
![Git log](screenshots/02_git_branch_log.png)

### Database design
![ER diagram](docs/er_diagram.png)
![Constraints](screenshots/04_constraints_report.png)

### Loading the data
![Load report](screenshots/05_load_report.png)
![Load report](screenshots/05_load_report2.png)
![Load report](screenshots/05_load_report3.png)
![Rejected rows](screenshots/05_rejected_rows.png)

### Business rules and access
![Blocked and allowed](screenshots/06_rules_blocked_and_allowed.png)
![Inactive account](screenshots/07_inactive_account.png)
![Wrong role](screenshots/07_wrong_role.png)

### Triggers and history
![Triggers](screenshots/08_triggers_list.png)
![Urgent alert](screenshots/08_urgent_alert.png)
![Audit log](screenshots/09_audit_log.png)

### Charts and findings
![Rwanda help-seeking](screenshots/10_chart1_rwanda_help.png)
![Country ranking](screenshots/10_chart2_ranking.png)
![Findings](screenshots/10_findings.png)

1. In 2020, about 57 in 100 women in the survey group did not seek help.
2. Injuries from spousal violence rose from 27.6% (2005) to 40.6% (2020).
3. Rwanda ranks 25th of 162 countries for lifetime partner violence (36.7%, 2023).

### Prediction
We compared two methods on 22 countries. Carrying the last value forward (average error 6.46) beat linear regression (8.76). The test is small, so the result is only a guide. Rwanda's 2025 value is 40.3%.

![Method test](screenshots/11_prediction_test.png)
![Saved predictions](screenshots/11_predictions_saved.png)

A new report from a country above the limit (40%) creates a `HIGH_NEED_REGION` alert.

![Alert at 40](screenshots/11_alert_limit_40.png)

### Ask your system (AI)
The AI user can only read five views. The model writes a query, and it is checked before it runs.

![Read-only proof](screenshots/12_ai_read_only_proof.png)
![Read-only proof](screenshots/12_ai_read_only_proof2.png)
![Question 1](screenshots/safeher_ai%20q1.png)
![Question 2](screenshots/safeher_ai%20q2.png)
![Question 3](screenshots/safeher_ai%20q3.png)

### Interface
![Case package](screenshots/13_interface_case_package.png)

### Live rule change
The limit is one constant in `safeher_rules_pkg`. At 45 the same report creates no alert.

![Limit changed](screenshots/14_limit_changed.png)
![No alert](screenshots/14_no_alert_limit_45.png)

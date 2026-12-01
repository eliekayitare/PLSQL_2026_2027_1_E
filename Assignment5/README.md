# Registrar Module 2.0 - Packages
Hirwa Imanzi  Kelly | ID 29567 | INSY 8311 Assignment 5

1. How the four packages depend on each other
•	Dependencies (phase 5.2 query 2): query 2 checks user_dependencies for reg_constants_pkg and reg_util_pkg (excluding self-references). Reg_constants_pkg is the base spec, reg_util_pkg depends on it, and both registrar_pkg and report_pkg build on those lower layers.
•	Execution order & why: run phase 0 (registrar_log / registrar_log_seq) first for log_action, then reg_constants_pkg, then reg_util_pkg, then registrar_pkg and report_pkg, followed by testing and cleanup—each layer relies on objects created earlier.
2. Public and private elements
•	Public & why needed: reg_constants_pkg exposes shared rule constants; reg_util_pkg exposes grading, rounding, seat, name, and rwf formatting helpers; registrar_pkg exposes enrollment, scoring, gpa recalculation, and session counter/summary routines; report_pkg exposes tuition functions, transcripts, and course reports.
•	Private in registrar_pkg & why hidden: can_enroll hides rule-order checks (r1–r4) behind enroll_student; log_action enforces consistent registrar_log auditing (r8); the five counters, g_session_start, and g_semester protect session state from external tampering or stale overrides.
•	Why the other three have no private elements: reg_constants_pkg is constants-only with no body, while reg_util_pkg and report_pkg expose all helper/report routines needed by callers and sql.
3. Answers to the readme questions
•	Q1 (phase 1): reg_constants_pkg has no body because it only declares constants; changing a constant in the spec and recompiling requires recompiling dependent packages (reg_util_pkg, registrar_pkg, report_pkg) and verifying valid status in user_objects.
•	Q2 (phase 3): the initialization block runs once per session on first reference to registrar_pkg; a second call in the same session reuses existing session state, while a new session runs it again.
•	Q3 (phase 5): counters did not reset after rollback because rollback undoes table dml while package variables live in session memory; the post-rollback summary keeps p1–p10 counts, whereas the p13 summary after reset_session resets the five counters to 0.
•	Q4 (phase 5.2): body-only changes keep the public spec unchanged so callers stay valid, whereas changing a specification (like step 6 recompilation) alters the public contract/constants and can invalidate dependent objects until recompiled.
4. Design decisions
•	Unprescribed choices: set c_pass_mark to 60 to match the d/f boundary in r6, set c_advanced_level_digit to '5' for 500-level courses (r4), and derived report grades from score via letter_grade (r6) instead of inconsistent stored grades.
•	Why can_enroll returns varchar2: it returns 'ok' or one of six specific failure strings, which boolean (true/false/null) cannot convey in sql.
5. Testing and verification
•	Per-phase checks: ran phase 0 setup/baselines, phase 1–2 package builds/queries/rollback test, phase 3 tuition/transcript/report calls, and phase 4 (p1–p15) + phase 5.2 dependency/cleanup checks, comparing against expected outputs and user_objects status with matching results.
•	Cross-checks that agreed: phase 0 baseline tuition and score-based grade counts matched report_pkg outputs, and p1–p15 results, log counts, and post-rollback state matched expectations.
6. Lessons learned
•	Follow strict execution order, keep scripts idempotent, enforce r9 (no commit/rollback inside packages), read sql%rowcount right after update, and separate table rollback state from session variables.
7. Challenges
•	Branching & repo setup: stayed on the dedicated assignment branch under assignment4/ to avoid submission disqualification.
•	Extra objects: checked user_objects and user_dependencies and safely retired old standalone routines once unused.
•	Ora-04068 after recompile: re-initialized package state in the session after recompiling stateful packages.
•	Assignment date mismatch: used relative sysdate/systimestamp markers and rollback isolation rather than hardcoding dates

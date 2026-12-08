# UHIS worklog

What was done each day, what broke and how it was fixed.

## Mon 7 Dec 2026

- **Phase 0, setup.** Created the two schemas in XEPDB1: `URUGO` (owns the tables) and `URUGO_API` (will own the packages and views), each with only the privileges it needs, plus the directory objects for the data and import folders. Added a network ACL so `URUGO_API` may call only `localhost:11434`. Called the local Ollama model (`qwen2.5:3b`) from PL/SQL with `UTL_HTTP`: HTTP status 200, answer "OK".
- Noted for the demo: the first AI call takes about 11 s because the model loads into memory; ask one warm-up question before presenting.
- Git: personal branch `28321_bonny_sebatware_finalproject` pushed to the course repo; a pre-push hook blocks any push to `main` or to another branch. `.gitignore` keeps the EICV data and passwords out of the repo.
- README written as the proposal: problem, 5 roles, EICV7 data with real row counts, rules R1-R6, questions Q1-Q6 and the scope.
- Decisions: locations are province and district only (EICV7 has no sector for a household); `SECTOR_INDICATOR` dropped, so 18 core tables.
- Phase 1 scripts written: one file per table in dependency order, seed data, `install.sql`, `uninstall.sql`.

## Tue 8 Dec 2026

- **Phase 1, schema.** Ran `install.sql` as `URUGO`: 26 tables (18 core, 6 support, 2 import), seed data loaded.
- Checks: 26 primary keys, 31 foreign keys, 85 check constraints, 18 unique keys; every foreign key has an index; 5 provinces, 30 districts, 16 services, 8 programmes, 8 rule limits; all 26 tables granted to `URUGO_API`. Script: `db/tests/phase1_checks.sql`.
- Problem: in PowerShell, `sqlplus ... @install.sql` failed with "The splatting operator '@' cannot be used". PowerShell reads a leading `@` as splatting. Fix: quote the script name, `'@install.sql'`, or run the command from `cmd`.

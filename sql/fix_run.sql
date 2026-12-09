-- fix_run.sql : small data fix found while checking the notebook outputs.
-- casualty_type 23 was given its old (2011) label. Since the 2024 DfT specification
-- code 23 means 'Personal Powered Transporter', which is what the 2025 data uses.
PROMPT ===== fix casualty_type 23 label =====
UPDATE lookup_codes SET label = 'Personal Powered Transporter'
 WHERE field_name = 'casualty_type' AND code = 23;
COMMIT;
SELECT field_name, code, label FROM lookup_codes WHERE field_name = 'casualty_type' AND code = 23;

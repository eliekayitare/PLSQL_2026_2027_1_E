-- Step 6B: Insert survey information and application roles.
-- Run once as HEHE_RW_PROJECT using F5.
SET SERVEROUTPUT ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

-- Make sure we are in the new Rwanda-only schema.
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW first.');
    END IF;
END;
/

-- Both the women's and men's files belong to the same survey.
-- The database generates the survey ID automatically.
INSERT INTO surveys (survey_name, survey_year, source_url)
VALUES ('Rwanda Demographic and Health Survey', 2025,
        'https://microdata.statistics.gov.rw/index.php/catalog/126');

-- Create the three application roles from the proposal.
-- These are application records, not Oracle database accounts.
INSERT INTO roles (role_name) VALUES ('ADMIN');
INSERT INTO roles (role_name) VALUES ('ANALYST');
INSERT INTO roles (role_name) VALUES ('OFFICER');

COMMIT;

-- Verify the reference data.
SELECT survey_id, survey_name, survey_year, source_url FROM surveys;
SELECT role_id, role_name FROM roles ORDER BY role_id;
SELECT COUNT(*) AS total_surveys FROM surveys;
SELECT COUNT(*) AS total_roles FROM roles;

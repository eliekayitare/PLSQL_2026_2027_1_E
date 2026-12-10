-- Run as HEHE_RW_PROJECT with F5.
SET SERVEROUTPUT ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
    IF USER <> 'HEHE_RW' THEN
        RAISE_APPLICATION_ERROR(-20001, 'Connect as HEHE_RW.');
    END IF;
END;
/

CREATE TABLE district_summary (
    district_id NUMBER REFERENCES districts(district_id),
    survey_id NUMBER REFERENCES surveys(survey_id),
    sample_size NUMBER NOT NULL CHECK (sample_size > 0),
    prevalence NUMBER NOT NULL CHECK (prevalence BETWEEN 0 AND 100),
    PRIMARY KEY (district_id, survey_id)
);

CREATE OR REPLACE TRIGGER trg_rw_district_alert
AFTER INSERT OR UPDATE ON district_summary
FOR EACH ROW
DECLARE
    v_id NUMBER;
    v_limit NUMBER;
BEGIN
    SELECT threshold_id, threshold_value INTO v_id, v_limit
    FROM thresholds WHERE threshold_name = 'DISTRICT_PREVALENCE';

    IF :NEW.prevalence > v_limit THEN
        BEGIN
            INSERT INTO alerts (district_id, survey_id, threshold_id,
                measured_value, threshold_at_alert, alert_type)
            VALUES (:NEW.district_id, :NEW.survey_id, v_id,
                :NEW.prevalence, v_limit, 'DISTRICT');
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN NULL; -- Keep the original alert.
        END;
    END IF;
END;
/
SHOW ERRORS TRIGGER trg_rw_district_alert

-- Refresh descriptive sample percentages for a common age range.
CREATE OR REPLACE PROCEDURE refresh_rw_district_summary AS
BEGIN
    pkg_rw_security.check_role('ADMIN');
    MERGE INTO district_summary d
    USING (
        SELECT r.district_id, r.survey_id, COUNT(*) AS sample_size,
            100 * SUM(CASE WHEN a.consumption_status = 'PAST_MONTH'
                THEN 1 ELSE 0 END) / COUNT(*) AS prevalence
        FROM respondents r JOIN alcohol_responses a
            ON r.respondent_id = a.respondent_id
        WHERE r.age BETWEEN 15 AND 49
        GROUP BY r.district_id, r.survey_id
    ) s
    ON (d.district_id = s.district_id AND d.survey_id = s.survey_id)
    WHEN MATCHED THEN UPDATE SET d.sample_size = s.sample_size,
        d.prevalence = s.prevalence
    WHEN NOT MATCHED THEN INSERT (district_id, survey_id, sample_size, prevalence)
        VALUES (s.district_id, s.survey_id, s.sample_size, s.prevalence);
END;
/
SHOW ERRORS PROCEDURE refresh_rw_district_summary

ACCEPT admin_pw CHAR PROMPT 'Current admin password: ' HIDE
BEGIN
    pkg_rw_security.login('admin', '&admin_pw');
    refresh_rw_district_summary;
    pkg_rw_security.logout;
    COMMIT;
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        pkg_rw_security.logout;
        RAISE;
END;
/
UNDEFINE admin_pw
SELECT COUNT(*) AS districts_summarized FROM district_summary;
SELECT d.district_name, s.sample_size, ROUND(s.prevalence, 2) AS sample_percent
FROM district_summary s JOIN districts d ON d.district_id = s.district_id
ORDER BY s.prevalence DESC;
SELECT COUNT(*) AS district_alerts FROM alerts WHERE alert_type = 'DISTRICT';

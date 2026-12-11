SET SERVEROUTPUT ON;

-- PHDS BULK PROCESSING AND REJECTION LOGGING

CREATE OR REPLACE PROCEDURE pr_log_covid_rejections
AS
    CURSOR cur_rejected IS
        SELECT
            s.batch_id,
            s.source_row_number,
            JSON_OBJECT(
                'staging_id' VALUE s.staging_id,
                'country' VALUE s.country,
                'country_code' VALUE s.country_code,
                'date_reported' VALUE s.date_reported,
                'new_cases' VALUE s.new_cases,
                'new_deaths' VALUE s.new_deaths,
                'cumulative_cases' VALUE s.cumulative_cases,
                'cumulative_deaths' VALUE s.cumulative_deaths,
                'who_region' VALUE s.who_region
                RETURNING CLOB
            ) AS raw_data,
            CASE
                WHEN TO_NUMBER(s.new_cases DEFAULT NULL
                     ON CONVERSION ERROR) < 0
                 AND TO_NUMBER(s.new_deaths DEFAULT NULL
                     ON CONVERSION ERROR) < 0
                THEN 'Negative case and death counts'

                WHEN TO_NUMBER(s.new_cases DEFAULT NULL
                     ON CONVERSION ERROR) < 0
                THEN 'Negative case count'

                ELSE 'Negative death count'
            END AS rejection_reason

        FROM stg_covid19 s

        WHERE s.batch_id = 1

          AND (
              TO_NUMBER(s.new_cases DEFAULT NULL
                  ON CONVERSION ERROR) < 0
              OR
              TO_NUMBER(s.new_deaths DEFAULT NULL
                  ON CONVERSION ERROR) < 0
          )

          AND NOT EXISTS (
              SELECT 1
              FROM rejected_records r
              WHERE r.batch_id = s.batch_id
                AND r.source_row_number =
                    s.source_row_number
          );

    TYPE t_number IS TABLE OF NUMBER;
    TYPE t_clob IS TABLE OF CLOB;
    TYPE t_reason IS TABLE OF VARCHAR2(1000);

    v_batch_ids t_number;
    v_row_numbers t_number;
    v_raw_data t_clob;
    v_reasons t_reason;

    v_total NUMBER := 0;

BEGIN

    OPEN cur_rejected;

    LOOP

        FETCH cur_rejected BULK COLLECT INTO
            v_batch_ids,
            v_row_numbers,
            v_raw_data,
            v_reasons
        LIMIT 1000;

        EXIT WHEN v_batch_ids.COUNT = 0;

        FORALL i IN 1 .. v_batch_ids.COUNT

            INSERT INTO rejected_records (
                batch_id,
                source_row_number,
                raw_data,
                rejection_reason,
                rejected_at
            )
            VALUES (
                v_batch_ids(i),
                v_row_numbers(i),
                v_raw_data(i),
                v_reasons(i),
                SYSTIMESTAMP
            );

        v_total := v_total + SQL%ROWCOUNT;

    END LOOP;

    CLOSE cur_rejected;

    DBMS_OUTPUT.PUT_LINE(
        'New rejected records logged: ' || v_total
    );

EXCEPTION
    WHEN OTHERS THEN

        IF cur_rejected%ISOPEN THEN
            CLOSE cur_rejected;
        END IF;

        RAISE;

END;
/

SHOW ERRORS PROCEDURE pr_log_covid_rejections;


-- Execute bulk processing

BEGIN
    pr_log_covid_rejections;
END;
/


-- Verify rejected records

SELECT
    batch_id,
    rejection_reason,
    COUNT(*) AS total_rejected
FROM rejected_records
GROUP BY batch_id, rejection_reason
ORDER BY batch_id, rejection_reason;


-- Verify that repeated execution
-- does not create duplicate rejection records

BEGIN
    pr_log_covid_rejections;
END;
/


-- Verify surveillance records remain unchanged

SELECT COUNT(*) AS total_surveillance_records
FROM surveillance_records;


-- Save verified changes

COMMIT;
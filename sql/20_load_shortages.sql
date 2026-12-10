CREATE TABLE shortage_records (
    shortage_id               NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_shortage PRIMARY KEY,
    source_record_id          VARCHAR2(100)  NOT NULL CONSTRAINT uq_shortage_src UNIQUE,
    medicine_id               NUMBER,
    generic_name              VARCHAR2(1000) NOT NULL,
    proprietary_name          VARCHAR2(1000),
    company_name              VARCHAR2(1000),
    package_ndc               VARCHAR2(100),
    dosage_form               VARCHAR2(500),
    therapeutic_categories    VARCHAR2(2000),
    status_normalized         VARCHAR2(30)   NOT NULL,
    availability_normalized   VARCHAR2(30),
    shortage_reason_category  VARCHAR2(200),
    initial_posting_date      DATE           NOT NULL,
    update_date               DATE,
    discontinued_date         DATE,
    CONSTRAINT fk_short_medicine FOREIGN KEY (medicine_id) REFERENCES medicines (medicine_id),
    CONSTRAINT ck_short_status CHECK (status_normalized IN
        ('current','resolved','discontinued','to_be_discontinued','other')),
    CONSTRAINT ck_short_avail CHECK (availability_normalized IS NULL OR availability_normalized IN
        ('available','limited','unavailable','not_reported','other'))
);

CREATE OR REPLACE PACKAGE pkg_shortage_load AS
    e_no_staging_data EXCEPTION;
    PROCEDURE load_shortages;
END pkg_shortage_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_shortage_load AS

    c_batch CONSTANT PLS_INTEGER := 2000;

    -- Turns 'YYYY-MM-DD' text into a DATE, or NULL if empty or invalid
    FUNCTION iso_date (p_text IN VARCHAR2) RETURN DATE IS
    BEGIN
        IF p_text IS NULL OR NOT REGEXP_LIKE(p_text, '^[0-9]{4}-[0-9]{2}-[0-9]{2}') THEN
            RETURN NULL;
        END IF;
        RETURN TO_DATE(SUBSTR(p_text, 1, 10), 'YYYY-MM-DD');
    EXCEPTION
        WHEN OTHERS THEN
            RETURN NULL;
    END iso_date;

    PROCEDURE load_shortages IS
        CURSOR c_src IS
            SELECT record_id, generic_name, proprietary_name, company_name, package_ndc,
                   dosage_form, therapeutic_categories, status_normalized,
                   availability_normalized, shortage_reason_category,
                   initial_posting_date, update_date, discontinued_date
              FROM stg_shortage_ext;

        TYPE t_src  IS TABLE OF c_src%ROWTYPE;
        TYPE t_sh   IS TABLE OF shortage_records%ROWTYPE;
        TYPE t_rej  IS TABLE OF rejected_records%ROWTYPE;
        TYPE t_ids  IS TABLE OF NUMBER  INDEX BY VARCHAR2(100);
        TYPE t_seen IS TABLE OF BOOLEAN INDEX BY VARCHAR2(100);

        v_rows     t_src;
        v_ok       t_sh;
        v_rej      t_rej;
        v_pkg      t_ids;
        v_seen     t_seen;
        v_sh       shortage_records%ROWTYPE;
        v_rejrow   rejected_records%ROWTYPE;
        v_init     DATE;
        v_upd      DATE;
        v_disc     DATE;
        v_reason   VARCHAR2(200);
        v_read     NUMBER := 0;
        v_loaded   NUMBER := 0;
        v_rejected NUMBER := 0;
        v_matched  NUMBER := 0;
        v_started  TIMESTAMP := SYSTIMESTAMP;
    BEGIN
        -- Look-up of package NDC code -> medicine_id, kept in memory for speed
        FOR p IN (SELECT ndc_package_code, medicine_id FROM medicine_packages) LOOP
            v_pkg(p.ndc_package_code) := p.medicine_id;
        END LOOP;

        DELETE FROM shortage_records;
        DELETE FROM rejected_records WHERE source_table = 'STG_SHORTAGE_EXT';

        OPEN c_src;
        LOOP
            FETCH c_src BULK COLLECT INTO v_rows LIMIT c_batch;
            EXIT WHEN v_rows.COUNT = 0;

            v_ok  := t_sh();
            v_rej := t_rej();

            FOR i IN 1 .. v_rows.COUNT LOOP
                v_init   := iso_date(v_rows(i).initial_posting_date);
                v_upd    := iso_date(v_rows(i).update_date);
                v_disc   := iso_date(v_rows(i).discontinued_date);
                v_reason := NULL;

                IF v_rows(i).record_id IS NULL THEN
                    v_reason := 'Missing record id';
                ELSIF v_rows(i).generic_name IS NULL THEN
                    v_reason := 'Missing generic name';
                ELSIF v_seen.EXISTS(v_rows(i).record_id) THEN
                    v_reason := 'Duplicate record id';
                ELSIF v_init IS NULL THEN
                    v_reason := 'Missing or invalid initial posting date';
                ELSIF v_rows(i).status_normalized IS NULL
                      OR v_rows(i).status_normalized NOT IN
                         ('current','resolved','discontinued','to_be_discontinued','other') THEN
                    v_reason := 'Unknown normalized status';
                ELSIF v_rows(i).availability_normalized IS NOT NULL
                      AND v_rows(i).availability_normalized NOT IN
                         ('available','limited','unavailable','not_reported','other') THEN
                    v_reason := 'Unknown availability value';
                ELSIF v_rows(i).update_date IS NOT NULL AND v_upd IS NULL THEN
                    v_reason := 'Invalid update date';
                ELSIF v_upd IS NOT NULL AND v_upd < v_init THEN
                    v_reason := 'Update date before initial posting date';
                END IF;

                IF v_reason IS NOT NULL THEN
                    v_rejrow.source_table  := 'STG_SHORTAGE_EXT';
                    v_rejrow.source_key    := SUBSTR(NVL(v_rows(i).record_id, 'no-id'), 1, 100);
                    v_rejrow.reject_reason := v_reason;
                    v_rejrow.raw_data      := SUBSTR(v_rows(i).record_id || '|' || v_rows(i).generic_name || '|'
                                              || v_rows(i).package_ndc || '|'
                                              || v_rows(i).status_normalized || '|'
                                              || v_rows(i).initial_posting_date || '|'
                                              || v_rows(i).update_date, 1, 4000);
                    v_rej.EXTEND;
                    v_rej(v_rej.LAST) := v_rejrow;
                ELSE
                    v_sh := NULL;
                    v_sh.source_record_id         := v_rows(i).record_id;
                    v_sh.generic_name             := v_rows(i).generic_name;
                    v_sh.proprietary_name         := v_rows(i).proprietary_name;
                    v_sh.company_name             := v_rows(i).company_name;
                    v_sh.package_ndc              := v_rows(i).package_ndc;
                    v_sh.dosage_form              := v_rows(i).dosage_form;
                    v_sh.therapeutic_categories   := v_rows(i).therapeutic_categories;
                    v_sh.status_normalized        := v_rows(i).status_normalized;
                    v_sh.availability_normalized  := v_rows(i).availability_normalized;
                    v_sh.shortage_reason_category := v_rows(i).shortage_reason_category;
                    v_sh.initial_posting_date     := v_init;
                    v_sh.update_date              := v_upd;
                    v_sh.discontinued_date        := v_disc;

                    IF v_rows(i).package_ndc IS NOT NULL AND v_pkg.EXISTS(v_rows(i).package_ndc) THEN
                        v_sh.medicine_id := v_pkg(v_rows(i).package_ndc);
                        v_matched := v_matched + 1;
                    END IF;

                    v_seen(v_rows(i).record_id) := TRUE;
                    v_ok.EXTEND;
                    v_ok(v_ok.LAST) := v_sh;
                END IF;
            END LOOP;

            FORALL i IN 1 .. v_ok.COUNT
                INSERT INTO shortage_records
                    (source_record_id, medicine_id, generic_name, proprietary_name, company_name,
                     package_ndc, dosage_form, therapeutic_categories, status_normalized,
                     availability_normalized, shortage_reason_category,
                     initial_posting_date, update_date, discontinued_date)
                VALUES
                    (v_ok(i).source_record_id, v_ok(i).medicine_id, v_ok(i).generic_name,
                     v_ok(i).proprietary_name, v_ok(i).company_name, v_ok(i).package_ndc,
                     v_ok(i).dosage_form, v_ok(i).therapeutic_categories, v_ok(i).status_normalized,
                     v_ok(i).availability_normalized, v_ok(i).shortage_reason_category,
                     v_ok(i).initial_posting_date, v_ok(i).update_date, v_ok(i).discontinued_date);

            FORALL i IN 1 .. v_rej.COUNT
                INSERT INTO rejected_records (source_table, source_key, reject_reason, raw_data)
                VALUES (v_rej(i).source_table, v_rej(i).source_key,
                        v_rej(i).reject_reason, v_rej(i).raw_data);

            v_read     := v_read + v_rows.COUNT;
            v_loaded   := v_loaded + v_ok.COUNT;
            v_rejected := v_rejected + v_rej.COUNT;
        END LOOP;
        CLOSE c_src;

        IF v_read = 0 THEN
            RAISE e_no_staging_data;
        END IF;

        INSERT INTO etl_run_log (source_table, rows_read, rows_loaded, rows_rejected,
                                 run_started, run_finished)
        VALUES ('STG_SHORTAGE_EXT', v_read, v_loaded, v_rejected, v_started, SYSTIMESTAMP);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Read: ' || v_read || '  Loaded: ' || v_loaded
                             || '  Rejected: ' || v_rejected
                             || '  Linked to a medicine: ' || v_matched);
    EXCEPTION
        WHEN e_no_staging_data THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20001,
                'No rows found in STG_SHORTAGE_EXT. Check data_dir and fda_drug_shortages.csv.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END load_shortages;

END pkg_shortage_load;
/

SET SERVEROUTPUT ON
EXEC pkg_shortage_load.load_shortages;

SELECT * FROM etl_run_log ORDER BY run_id;
SELECT reject_reason, COUNT(*) AS how_many
FROM rejected_records WHERE source_table = 'STG_SHORTAGE_EXT' GROUP BY reject_reason;
SELECT status_normalized, COUNT(*) AS how_many FROM shortage_records GROUP BY status_normalized ORDER BY 2 DESC;
SELECT COUNT(*) AS linked_to_my_medicines FROM shortage_records WHERE medicine_id IS NOT NULL;
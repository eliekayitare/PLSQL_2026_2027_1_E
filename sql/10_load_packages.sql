CREATE OR REPLACE PACKAGE pkg_package_load AS
    e_no_staging_data EXCEPTION;
    e_no_medicines    EXCEPTION;
    PROCEDURE load_packages;
END pkg_package_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_package_load AS

    c_batch CONSTANT PLS_INTEGER := 5000;

    FUNCTION to_date_safe (p_text IN VARCHAR2) RETURN DATE IS
    BEGIN
        IF p_text IS NULL OR NOT REGEXP_LIKE(p_text, '^[0-9]{8}$') THEN
            RETURN NULL;
        END IF;
        RETURN TO_DATE(p_text, 'YYYYMMDD');
    EXCEPTION
        WHEN OTHERS THEN
            RETURN NULL;
    END to_date_safe;

    PROCEDURE load_packages IS
        CURSOR c_src IS
            SELECT productid, productndc, ndcpackagecode, packagedescription,
                   startmarketingdate, endmarketingdate, ndc_exclude_flag, sample_package
              FROM stg_package_ext;

        TYPE t_src  IS TABLE OF c_src%ROWTYPE;
        TYPE t_pkg  IS TABLE OF medicine_packages%ROWTYPE;
        TYPE t_rej  IS TABLE OF rejected_records%ROWTYPE;
        TYPE t_ids  IS TABLE OF NUMBER  INDEX BY VARCHAR2(100);
        TYPE t_seen IS TABLE OF BOOLEAN INDEX BY VARCHAR2(30);

        v_rows     t_src;
        v_ok       t_pkg;
        v_rej      t_rej;
        v_medmap   t_ids;
        v_seen     t_seen;
        v_pkg      medicine_packages%ROWTYPE;
        v_rejrow   rejected_records%ROWTYPE;
        v_start    DATE;
        v_end      DATE;
        v_reason   VARCHAR2(200);
        v_read     NUMBER := 0;
        v_loaded   NUMBER := 0;
        v_rejected NUMBER := 0;
        v_started  TIMESTAMP := SYSTIMESTAMP;
    BEGIN
        -- Look-up of FDA product id -> medicine_id, kept in memory for speed
        FOR m IN (SELECT medicine_id, fda_product_id FROM medicines) LOOP
            v_medmap(m.fda_product_id) := m.medicine_id;
        END LOOP;

        IF v_medmap.COUNT = 0 THEN
            RAISE e_no_medicines;
        END IF;

        -- Full reload of packages and their old rejects
        DELETE FROM medicine_packages;
        DELETE FROM rejected_records WHERE source_table = 'STG_PACKAGE_EXT';

        OPEN c_src;
        LOOP
            FETCH c_src BULK COLLECT INTO v_rows LIMIT c_batch;
            EXIT WHEN v_rows.COUNT = 0;

            v_ok  := t_pkg();
            v_rej := t_rej();

            FOR i IN 1 .. v_rows.COUNT LOOP
                v_start  := to_date_safe(v_rows(i).startmarketingdate);
                v_end    := to_date_safe(v_rows(i).endmarketingdate);
                v_reason := NULL;

                IF v_rows(i).ndcpackagecode IS NULL THEN
                    v_reason := 'Missing package NDC code';
                ELSIF v_rows(i).productid IS NULL THEN
                    v_reason := 'Missing PRODUCTID';
                ELSIF NOT v_medmap.EXISTS(v_rows(i).productid) THEN
                    v_reason := 'No matching product in medicines (orphan package)';
                ELSIF v_rows(i).ndc_exclude_flag = 'Y' THEN
                    v_reason := 'Excluded by FDA (NDC_EXCLUDE_FLAG = Y)';
                ELSIF v_seen.EXISTS(v_rows(i).ndcpackagecode) THEN
                    v_reason := 'Duplicate package NDC code';
                ELSIF v_rows(i).startmarketingdate IS NOT NULL AND v_start IS NULL THEN
                    v_reason := 'Invalid start date';
                ELSIF v_rows(i).endmarketingdate IS NOT NULL AND v_end IS NULL THEN
                    v_reason := 'Invalid end date';
                ELSIF v_start IS NOT NULL AND v_end IS NOT NULL AND v_end < v_start THEN
                    v_reason := 'End date before start date';
                END IF;

                IF v_reason IS NOT NULL THEN
                    v_rejrow.source_table  := 'STG_PACKAGE_EXT';
                    v_rejrow.source_key    := v_rows(i).ndcpackagecode;
                    v_rejrow.reject_reason := v_reason;
                    v_rejrow.raw_data      := SUBSTR(v_rows(i).productid || '|' || v_rows(i).productndc || '|'
                                              || v_rows(i).ndcpackagecode || '|'
                                              || v_rows(i).startmarketingdate || '|'
                                              || v_rows(i).endmarketingdate || '|'
                                              || v_rows(i).ndc_exclude_flag, 1, 4000);
                    v_rej.EXTEND;
                    v_rej(v_rej.LAST) := v_rejrow;
                ELSE
                    v_pkg := NULL;
                    v_pkg.medicine_id         := v_medmap(v_rows(i).productid);
                    v_pkg.ndc_package_code    := v_rows(i).ndcpackagecode;
                    v_pkg.package_description := v_rows(i).packagedescription;
                    v_pkg.start_date          := v_start;
                    v_pkg.end_date            := v_end;
                    v_pkg.is_sample           := CASE WHEN v_rows(i).sample_package = 'Y'
                                                      THEN 'Y' ELSE 'N' END;
                    v_seen(v_rows(i).ndcpackagecode) := TRUE;
                    v_ok.EXTEND;
                    v_ok(v_ok.LAST) := v_pkg;
                END IF;
            END LOOP;

            FORALL i IN 1 .. v_ok.COUNT
                INSERT INTO medicine_packages
                    (medicine_id, ndc_package_code, package_description,
                     start_date, end_date, is_sample)
                VALUES
                    (v_ok(i).medicine_id, v_ok(i).ndc_package_code, v_ok(i).package_description,
                     v_ok(i).start_date, v_ok(i).end_date, v_ok(i).is_sample);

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
        VALUES ('STG_PACKAGE_EXT', v_read, v_loaded, v_rejected, v_started, SYSTIMESTAMP);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Read: ' || v_read || '  Loaded: ' || v_loaded
                             || '  Rejected: ' || v_rejected);
    EXCEPTION
        WHEN e_no_medicines THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20002, 'Table MEDICINES is empty. Run pkg_medicine_load.load_products first.');
        WHEN e_no_staging_data THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20001, 'No rows found in STG_PACKAGE_EXT. Check data_dir and package.txt.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END load_packages;

END pkg_package_load;
/
CREATE OR REPLACE PACKAGE pkg_medicine_load AS
    e_no_staging_data EXCEPTION;
    PROCEDURE load_products;
END pkg_medicine_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_medicine_load AS

    c_batch CONSTANT PLS_INTEGER := 5000;

    -- Turns 'YYYYMMDD' text into a DATE, or NULL if the text is empty or invalid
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

    PROCEDURE load_products IS
        CURSOR c_src IS
            SELECT p.productid, p.productndc, p.producttypename, p.proprietaryname,
                   p.nonproprietaryname, p.dosageformname, p.routename,
                   p.startmarketingdate, p.endmarketingdate, p.labelername,
                   p.substancename, p.deaschedule,
                   (SELECT MAX(CASE m.cat WHEN 'VERY_SEVERE' THEN 3
                                          WHEN 'SEVERE'      THEN 2
                                          ELSE 1 END)
                      FROM (SELECT substance_name AS nm, rw_category AS cat
                              FROM rw_controlled_substances
                             WHERE substance_type IN ('NARCOTIC','PSYCHOTROPIC')
                            UNION ALL
                            SELECT a.us_name, r.rw_category
                              FROM substance_aliases a
                              JOIN rw_controlled_substances r ON r.substance_name = a.rw_name) m
                     WHERE REGEXP_LIKE(UPPER(p.substancename),
                                       '(^|[^A-Z])' || m.nm || '([^A-Z]|$)')) AS rw_rank
              FROM stg_product_ext p;

        TYPE t_src IS TABLE OF c_src%ROWTYPE;
        TYPE t_med IS TABLE OF medicines%ROWTYPE;
        TYPE t_rej IS TABLE OF rejected_records%ROWTYPE;
        TYPE t_cat IS TABLE OF NUMBER INDEX BY VARCHAR2(100);

        v_rows      t_src;
        v_ok        t_med;
        v_rej       t_rej;
        v_cat       t_cat;
        v_med       medicines%ROWTYPE;
        v_rejrow    rejected_records%ROWTYPE;
        v_start     DATE;
        v_end       DATE;
        v_reason    VARCHAR2(200);
        v_read      NUMBER := 0;
        v_loaded    NUMBER := 0;
        v_rejected  NUMBER := 0;
        v_started   TIMESTAMP := SYSTIMESTAMP;
    BEGIN
        -- Full reload: clear the clean tables and old product rejects first
        DELETE FROM medicine_packages;
        DELETE FROM medicines;
        DELETE FROM rejected_records WHERE source_table = 'STG_PRODUCT_EXT';

        FOR c IN (SELECT category_id, category_name FROM categories) LOOP
            v_cat(c.category_name) := c.category_id;
        END LOOP;

        OPEN c_src;
        LOOP
            FETCH c_src BULK COLLECT INTO v_rows LIMIT c_batch;
            EXIT WHEN v_rows.COUNT = 0;

            v_ok  := t_med();
            v_rej := t_rej();

            FOR i IN 1 .. v_rows.COUNT LOOP
                v_start  := to_date_safe(v_rows(i).startmarketingdate);
                v_end    := to_date_safe(v_rows(i).endmarketingdate);
                v_reason := NULL;

                IF v_rows(i).productid IS NULL THEN
                    v_reason := 'Missing PRODUCTID';
                ELSIF v_rows(i).proprietaryname IS NULL THEN
                    v_reason := 'Missing product name';
                ELSIF v_start IS NULL THEN
                    v_reason := 'Missing or invalid start marketing date';
                ELSIF v_rows(i).endmarketingdate IS NOT NULL AND v_end IS NULL THEN
                    v_reason := 'Invalid end marketing date';
                ELSIF v_end < v_start THEN
                    v_reason := 'End marketing date before start date';
                ELSIF v_rows(i).producttypename IS NULL
                      OR NOT v_cat.EXISTS(v_rows(i).producttypename) THEN
                    v_reason := 'Unknown product type';
                END IF;

                IF v_reason IS NOT NULL THEN
                    v_rejrow.source_table  := 'STG_PRODUCT_EXT';
                    v_rejrow.source_key    := v_rows(i).productid;
                    v_rejrow.reject_reason := v_reason;
                    v_rejrow.raw_data      := SUBSTR(v_rows(i).productid || '|' || v_rows(i).productndc || '|'
                                              || v_rows(i).proprietaryname || '|'
                                              || v_rows(i).startmarketingdate || '|'
                                              || v_rows(i).endmarketingdate, 1, 4000);
                    v_rej.EXTEND;
                    v_rej(v_rej.LAST) := v_rejrow;
                ELSE
                    v_med := NULL;
                    v_med.fda_product_id       := v_rows(i).productid;
                    v_med.product_ndc          := v_rows(i).productndc;
                    v_med.brand_name           := v_rows(i).proprietaryname;
                    v_med.generic_name         := v_rows(i).nonproprietaryname;
                    v_med.dosage_form          := v_rows(i).dosageformname;
                    v_med.route_name           := v_rows(i).routename;
                    v_med.substance_name       := v_rows(i).substancename;
                    v_med.labeler_name         := v_rows(i).labelername;
                    v_med.category_id          := v_cat(v_rows(i).producttypename);
                    v_med.dea_schedule         := v_rows(i).deaschedule;
                    v_med.marketing_start_date := v_start;
                    v_med.marketing_end_date   := v_end;
                    v_med.rw_category          := CASE v_rows(i).rw_rank
                                                    WHEN 3 THEN 'VERY_SEVERE'
                                                    WHEN 2 THEN 'SEVERE'
                                                    WHEN 1 THEN 'SIMPLE'
                                                    ELSE NULL END;

                    -- Dispensing rules (see rules 1 to 4 in the chat)
                    IF v_rows(i).rw_rank IS NOT NULL THEN
                        IF v_rows(i).rw_rank = 3 AND v_rows(i).deaschedule IS NULL THEN
                            v_med.dispensing_type   := 'PROHIBITED';
                            v_med.dispensing_reason := 'Rwanda very severe drug with no US medical schedule';
                        ELSE
                            v_med.dispensing_type   := 'SPECIAL_AUTH';
                            v_med.dispensing_reason := 'Rwanda Ministerial Order 1/2019: written prescription';
                        END IF;
                    ELSIF v_rows(i).deaschedule IS NOT NULL THEN
                        v_med.dispensing_type   := 'PRESCRIPTION';
                        v_med.dispensing_reason := 'US DEA schedule ' || v_rows(i).deaschedule;
                    ELSIF v_rows(i).producttypename = 'HUMAN OTC DRUG' THEN
                        v_med.dispensing_type   := 'OTC';
                        v_med.dispensing_reason := 'FDA product type: human OTC drug';
                    ELSE
                        v_med.dispensing_type   := 'PRESCRIPTION';
                        v_med.dispensing_reason := 'FDA product type: ' || v_rows(i).producttypename;
                    END IF;

                    v_ok.EXTEND;
                    v_ok(v_ok.LAST) := v_med;
                END IF;
            END LOOP;

            FORALL i IN 1 .. v_ok.COUNT
                INSERT INTO medicines
                    (fda_product_id, product_ndc, brand_name, generic_name, dosage_form,
                     route_name, substance_name, labeler_name, category_id,
                     dispensing_type, dispensing_reason, dea_schedule, rw_category,
                     marketing_start_date, marketing_end_date)
                VALUES
                    (v_ok(i).fda_product_id, v_ok(i).product_ndc, v_ok(i).brand_name,
                     v_ok(i).generic_name, v_ok(i).dosage_form, v_ok(i).route_name,
                     v_ok(i).substance_name, v_ok(i).labeler_name, v_ok(i).category_id,
                     v_ok(i).dispensing_type, v_ok(i).dispensing_reason, v_ok(i).dea_schedule,
                     v_ok(i).rw_category, v_ok(i).marketing_start_date,
                     v_ok(i).marketing_end_date);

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
        VALUES ('STG_PRODUCT_EXT', v_read, v_loaded, v_rejected, v_started, SYSTIMESTAMP);
        COMMIT;

        DBMS_OUTPUT.PUT_LINE('Read: ' || v_read || '  Loaded: ' || v_loaded
                             || '  Rejected: ' || v_rejected);
    EXCEPTION
        WHEN e_no_staging_data THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20001, 'No rows found in STG_PRODUCT_EXT. Check data_dir and product.txt.');
        WHEN OTHERS THEN
            ROLLBACK;
            RAISE;
    END load_products;

END pkg_medicine_load;
/
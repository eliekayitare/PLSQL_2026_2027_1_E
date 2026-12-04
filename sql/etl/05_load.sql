
-- LOAD: loading  good raw rows into the real tables.
--   load_reference : provinces, districts, categories, crops
--   load_harvest   : one row per plot, 1,000 rows at a time
--                    (BULK COLLECT ... LIMIT and FORALL);
--                    bad rows go to load_rejects with a reason
--   load_losses    : one loss row per farmer and crop


CREATE OR REPLACE PACKAGE pkg_load AS
    PROCEDURE load_reference;
    PROCEDURE load_harvest(p_run_id   IN  NUMBER,
                           p_read     OUT NUMBER,
                           p_rejected OUT NUMBER);
    PROCEDURE load_losses(p_loaded OUT NUMBER);
END pkg_load;
/

CREATE OR REPLACE PACKAGE BODY pkg_load AS

    -- ---- Reference tables: every name that appears in the CSV
    PROCEDURE load_reference IS
    BEGIN
        INSERT INTO provinces (province_name)
        SELECT DISTINCT TRIM(s1q1) FROM raw_harvest
        WHERE  TRIM(s1q1) IS NOT NULL;

        -- A district belongs to one province
        INSERT INTO districts (district_name, province_id)
        SELECT r.district_name, p.province_id
        FROM  (SELECT TRIM(s1q2) AS district_name,
                      MIN(TRIM(s1q1)) AS province_name
               FROM   raw_harvest
               WHERE  TRIM(s1q2) IS NOT NULL
               GROUP  BY TRIM(s1q2)) r
        JOIN   provinces p ON p.province_name = r.province_name;

        INSERT INTO crop_categories (category_name)
        SELECT DISTINCT NVL(TRIM(cropcategory), 'Other') FROM raw_harvest
        WHERE  TRIM(s2q4) IS NOT NULL;

        -- A crop belongs to one category
        INSERT INTO crops (crop_name, category_id)
        SELECT r.crop_name, c.category_id
        FROM  (SELECT TRIM(s2q4) AS crop_name,
                      MIN(NVL(TRIM(cropcategory), 'Other')) AS category_name
               FROM   raw_harvest
               WHERE  TRIM(s2q4) IS NOT NULL
               GROUP  BY TRIM(s2q4)) r
        JOIN   crop_categories c ON c.category_name = r.category_name;
    END load_reference;

    -- ---- Harvest rows, in batches of 1,000 ---------------------
    PROCEDURE load_harvest(p_run_id   IN  NUMBER,
                           p_read     OUT NUMBER,
                           p_rejected OUT NUMBER) IS
        CURSOR c_raw IS
            SELECT * FROM raw_harvest ORDER BY pkg_transform.to_num(id);

        TYPE t_raw_list     IS TABLE OF raw_harvest%ROWTYPE;
        TYPE t_harvest_list IS TABLE OF harvest_records%ROWTYPE;
        TYPE t_reject_list  IS TABLE OF load_rejects%ROWTYPE;
        TYPE t_id_by_name   IS TABLE OF NUMBER INDEX BY VARCHAR2(100);

        v_raw       t_raw_list;               -- one batch from the CSV
        v_good      t_harvest_list := t_harvest_list();
        v_good_raw  t_raw_list     := t_raw_list();  -- same rows, raw
        v_rejects   t_reject_list  := t_reject_list();
        v_districts t_id_by_name;             -- 'Gasabo' -> 4
        v_crops     t_id_by_name;             -- 'Maize'  -> 12
        v_reason    VARCHAR2(30);
        v_index     PLS_INTEGER;

        -- ORA-24381 = "some rows of the FORALL failed"
        e_bulk_errors EXCEPTION;
        PRAGMA EXCEPTION_INIT(e_bulk_errors, -24381);

        -- Add one raw row to the reject list
        PROCEDURE add_reject(p_row IN raw_harvest%ROWTYPE,
                             p_why IN VARCHAR2) IS
        BEGIN
            v_rejects.EXTEND;
            v_rejects(v_rejects.LAST).run_id        := p_run_id;
            v_rejects(v_rejects.LAST).source_row_id := p_row.id;
            v_rejects(v_rejects.LAST).reason        := p_why;
            v_rejects(v_rejects.LAST).raw_district  := p_row.s1q2;
            v_rejects(v_rejects.LAST).raw_crop      := p_row.s2q4;
            v_rejects(v_rejects.LAST).raw_value     := p_row.s2q22;
        END add_reject;

        -- Turn one good raw row into a harvest_records row
        PROCEDURE add_good(p_row IN raw_harvest%ROWTYPE) IS
        BEGIN
            v_good.EXTEND;
            v_good_raw.EXTEND;
            v_good_raw(v_good_raw.LAST) := p_row;
            v_good(v_good.LAST).source_row_id   := pkg_transform.to_num(p_row.id);
            v_good(v_good.LAST).segment_id      := pkg_transform.to_num(p_row.segment_id);
            v_good(v_good.LAST).farmer_no       := pkg_transform.to_num(p_row.s1q6);
            v_good(v_good.LAST).plot_no         := pkg_transform.to_num(p_row.s2q1);
            v_good(v_good.LAST).district_id     := v_districts(TRIM(p_row.s1q2));
            v_good(v_good.LAST).crop_id         := v_crops(TRIM(p_row.s2q4));
            v_good(v_good.LAST).plot_area_sqm   := pkg_transform.to_num(p_row.s2q2);
            v_good(v_good.LAST).plot_harvest_kg := pkg_transform.to_num(p_row.s2q21);
            v_good(v_good.LAST).crop_harvest_kg := pkg_transform.to_num(p_row.s2q22);
            v_good(v_good.LAST).sold_kg         := pkg_transform.to_num(p_row.s2q26);
            v_good(v_good.LAST).household_kg    := pkg_transform.to_num(p_row.s2q29);
            v_good(v_good.LAST).stored_kg       := pkg_transform.to_num(p_row.s2q36);
            v_good(v_good.LAST).created_at      := SYSDATE;
        END add_good;

    BEGIN
        p_read     := 0;
        p_rejected := 0;

        -- Name -> id lists, read once (faster than one query per row)
        FOR d IN (SELECT district_id, district_name FROM districts) LOOP
            v_districts(d.district_name) := d.district_id;
        END LOOP;
        FOR c IN (SELECT crop_id, crop_name FROM crops) LOOP
            v_crops(c.crop_name) := c.crop_id;
        END LOOP;

        OPEN c_raw;
        LOOP
            FETCH c_raw BULK COLLECT INTO v_raw LIMIT 1000;
            EXIT WHEN v_raw.COUNT = 0;
            p_read := p_read + v_raw.COUNT;

            -- 1. Sort the batch into good rows and rejects
            FOR i IN 1 .. v_raw.COUNT LOOP
                v_reason := pkg_validate.reject_reason(v_raw(i));
                IF v_reason IS NULL THEN
                    add_good(v_raw(i));
                ELSE
                    add_reject(v_raw(i), v_reason);
                END IF;
            END LOOP;

            -- 2. Insert all good rows in one go. SAVE EXCEPTIONS =
            --    keep going if a row fails, and list the failures.
            BEGIN
                FORALL i IN 1 .. v_good.COUNT SAVE EXCEPTIONS
                    INSERT INTO harvest_records VALUES v_good(i);
            EXCEPTION
                WHEN e_bulk_errors THEN
                    FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
                        v_index := SQL%BULK_EXCEPTIONS(j).ERROR_INDEX;
                        -- ORA-00001 = the unique key uq_harvest_plot
                        IF SQL%BULK_EXCEPTIONS(j).ERROR_CODE = 1 THEN
                            add_reject(v_good_raw(v_index), 'DUPLICATE_ROW');
                        ELSE
                            add_reject(v_good_raw(v_index), 'DB_ERROR');
                        END IF;
                    END LOOP;
            END;

            -- 3. Save this batch's rejects, then empty the lists
            FORALL i IN 1 .. v_rejects.COUNT
                INSERT INTO load_rejects VALUES v_rejects(i);
            p_rejected := p_rejected + v_rejects.COUNT;

            v_good.DELETE;
            v_good_raw.DELETE;
            v_rejects.DELETE;
        END LOOP;
        CLOSE c_raw;
    END load_harvest;

    -- ---- Loss: once per farmer and crop ------------------------
    -- The survey repeats the loss answer on every plot of the
    -- same crop, so we take it from the first plot only.
    PROCEDURE load_losses(p_loaded OUT NUMBER) IS
    BEGIN
        INSERT INTO loss_records
            (record_id, total_loss_kg, transport_kg, storage_kg,
             processing_kg, packaging_kg, sales_kg, harvesting_kg)
        SELECT record_id,
               pkg_transform.to_num(s2q39), pkg_transform.to_num(s2q46),
               pkg_transform.to_num(s2q47), pkg_transform.to_num(s2q48),
               pkg_transform.to_num(s2q49), pkg_transform.to_num(s2q50),
               pkg_transform.to_num(s2q45)
        FROM (SELECT h.record_id, r.s2q39, r.s2q45, r.s2q46, r.s2q47,
                     r.s2q48, r.s2q49, r.s2q50,
                     -- 1 = the first plot of this farmer and crop
                     ROW_NUMBER() OVER (PARTITION BY h.segment_id, h.farmer_no,
                                                     h.crop_id
                                        ORDER BY h.source_row_id) AS plot_order
              FROM   harvest_records h
              JOIN   raw_harvest r
                     ON pkg_transform.to_num(r.id) = h.source_row_id
              WHERE  h.entered_by IS NULL)
        WHERE plot_order = 1
        AND   pkg_transform.to_num(s2q39) IS NOT NULL;

        p_loaded := SQL%ROWCOUNT;     -- how many rows the INSERT added
    END load_losses;

END pkg_load;
/

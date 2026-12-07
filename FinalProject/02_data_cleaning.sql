-- ==========================================
-- FILE: 02_data_cleaning.sql
-- Purpose: Move clean data from staging to main tables
-- ==========================================
SET SERVEROUTPUT ON

DECLARE
    v_partner_code VARCHAR2(10);
    v_product_code VARCHAR2(20);
    v_year NUMBER;
    v_rate NUMBER;
    v_error_reason VARCHAR2(255);
    v_clean_count NUMBER := 0;
    v_error_count NUMBER := 0;
BEGIN
    -- 1. Clear existing data in the correct order (Children first!)
    DELETE FROM alerts;
    DELETE FROM history_log;
    DELETE FROM predictions;
    DELETE FROM tariffs;
    DELETE FROM tariff_errors;
    DELETE FROM partners;
    DELETE FROM products;

    -- 2. Loop through the staging table
    FOR rec IN (SELECT * FROM staging_tariffs) LOOP
        v_error_reason := NULL;

        -- Clean Year
        BEGIN
            v_year := TO_NUMBER(TRIM(rec.raw_year));
        EXCEPTION WHEN OTHERS THEN
            v_error_reason := 'Invalid Year format';
        END;

        -- Clean Product Code
        v_product_code := TRIM(rec.raw_product_code);
        IF v_product_code IS NULL THEN
            v_error_reason := 'Missing product code';
        END IF;

        -- Clean Rate
        BEGIN
            v_rate := TO_NUMBER(REPLACE(TRIM(rec.raw_rate), ',', '.'));
            IF v_rate < 0 THEN
                v_error_reason := 'Negative tariff rate';
            END IF;
        EXCEPTION WHEN OTHERS THEN
            v_error_reason := 'Missing or invalid rate';
        END;

        -- Insert into Error Table or Clean Table
        IF v_error_reason IS NOT NULL THEN
            INSERT INTO tariff_errors (error_id, year, partner_code, product_code, mfn_rate, applied_rate, error_reason)
            VALUES (seq_error.NEXTVAL, v_year, rec.raw_partner_code, v_product_code, rec.raw_rate, rec.raw_rate, v_error_reason);
            v_error_count := v_error_count + 1;
        ELSE
            -- Insert Partner if not exists
            BEGIN
                INSERT INTO partners (partner_code, partner_name) VALUES (TRIM(rec.raw_partner_code), TRIM(rec.raw_partner_name));
            EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL; WHEN OTHERS THEN NULL; END;

            -- Insert Product if not exists
            BEGIN
                INSERT INTO products (product_code, product_name, category) VALUES (v_product_code, TRIM(rec.raw_product_desc), 'Imported');
            EXCEPTION WHEN DUP_VAL_ON_INDEX THEN NULL; END;

            -- Insert Clean Tariff
            INSERT INTO tariffs (tariff_id, year, partner_code, product_code, mfn_rate, applied_rate)
            VALUES (seq_tariff.NEXTVAL, v_year, TRIM(rec.raw_partner_code), v_product_code, v_rate, v_rate);
            
            v_clean_count := v_clean_count + 1;
        END IF;
    END LOOP;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('Data cleaning complete.');
    DBMS_OUTPUT.PUT_LINE('Clean Rows Loaded: ' || v_clean_count);
    DBMS_OUTPUT.PUT_LINE('Rejected Rows: ' || v_error_count);
END;
/
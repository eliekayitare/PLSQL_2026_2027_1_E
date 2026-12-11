-- Additive, rerunnable migration for an existing AgriFin schema created
-- before the application workflow. Run as the AgriFin schema owner.
DECLARE
    l_constraint_count PLS_INTEGER;
    l_index_count PLS_INTEGER;

    PROCEDURE add_column(
        p_table_name  IN VARCHAR2,
        p_column_name IN VARCHAR2,
        p_definition  IN VARCHAR2
    ) IS
        l_count PLS_INTEGER;
    BEGIN
        SELECT COUNT(*)
        INTO l_count
        FROM user_tab_columns
        WHERE table_name = UPPER(p_table_name)
          AND column_name = UPPER(p_column_name);

        IF l_count = 0 THEN
            EXECUTE IMMEDIATE
                'ALTER TABLE ' || p_table_name || ' ADD (' || p_definition || ')';
        END IF;
    END add_column;
BEGIN
    add_column(
        'HARVESTS',
        'VERIFICATION_STATUS',
        'verification_status VARCHAR2(20) DEFAULT ''PENDING'' NOT NULL'
    );
    add_column('HARVESTS', 'VERIFIED_BY', 'verified_by VARCHAR2(100)');
    add_column('HARVESTS', 'VERIFIED_AT', 'verified_at TIMESTAMP');
    add_column('HARVESTS', 'REVIEW_NOTES', 'review_notes VARCHAR2(1000)');
    add_column('LOANS', 'REVIEWED_BY', 'reviewed_by VARCHAR2(100)');
    add_column('LOANS', 'REVIEWED_AT', 'reviewed_at TIMESTAMP');
    add_column('LOANS', 'REVIEW_NOTES', 'review_notes VARCHAR2(1000)');
    add_column('LOANS', 'DISBURSED_AT', 'disbursed_at TIMESTAMP');
    add_column('LOANS', 'LOAN_PURPOSE', 'loan_purpose VARCHAR2(1000)');
    add_column(
        'LOANS',
        'TARGET_COMMODITY_ID',
        'target_commodity_id NUMBER REFERENCES commodities(commodity_id)'
    );

    SELECT COUNT(*)
    INTO l_constraint_count
    FROM user_tables
    WHERE table_name = 'HARVEST_PRICE_DEVIATION_LOG';

    IF l_constraint_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE harvest_price_deviation_log (
                deviation_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                farmer_id NUMBER NOT NULL,
                commodity_id NUMBER NOT NULL,
                season_code VARCHAR2(20) NOT NULL,
                listing_price_rwf NUMBER(12,2) NOT NULL,
                benchmark_price_rwf NUMBER(12,2) NOT NULL,
                deviation_pct NUMBER(8,2) NOT NULL,
                actor_username VARCHAR2(100) NOT NULL,
                attempted_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT chk_harvest_deviation_benchmark CHECK (
                    listing_price_rwf > 0 AND benchmark_price_rwf > 0
                )
            )
        ]';
    END IF;

    SELECT COUNT(*)
    INTO l_constraint_count
    FROM user_constraints
    WHERE constraint_name = 'CHK_HARVEST_VERIFICATION_STATUS';

    IF l_constraint_count = 0 THEN
        EXECUTE IMMEDIATE
            'ALTER TABLE HARVESTS ADD CONSTRAINT ' ||
            'CHK_HARVEST_VERIFICATION_STATUS CHECK ' ||
            '(verification_status IN (''PENDING'', ''VERIFIED'', ''REJECTED''))';
    END IF;

    SELECT COUNT(*)
    INTO l_constraint_count
    FROM user_tables
    WHERE table_name = 'COMMODITY_PRICE_POLICIES';

    IF l_constraint_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE commodity_price_policies (
                commodity_id NUMBER PRIMARY KEY REFERENCES commodities(commodity_id),
                minimum_price_rwf NUMBER(12,2) NOT NULL,
                agreed_price_rwf NUMBER(12,2) NOT NULL,
                maximum_price_rwf NUMBER(12,2) NOT NULL,
                updated_by VARCHAR2(100) NOT NULL,
                updated_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT chk_commodity_policy_prices CHECK (
                    minimum_price_rwf > 0
                    AND minimum_price_rwf <= agreed_price_rwf
                    AND agreed_price_rwf <= maximum_price_rwf
                )
            )
        ]';
    END IF;

    SELECT COUNT(*)
    INTO l_constraint_count
    FROM user_tables
    WHERE table_name = 'HARVEST_SALES';

    IF l_constraint_count = 0 THEN
        EXECUTE IMMEDIATE q'[
            CREATE TABLE harvest_sales (
                sale_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
                harvest_id NUMBER NOT NULL REFERENCES harvests(harvest_id),
                quantity_kg NUMBER(10,2) NOT NULL,
                price_per_kg NUMBER(12,2) NOT NULL,
                gross_amount_rwf NUMBER(14,2) NOT NULL,
                sold_at TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
                CONSTRAINT chk_harvest_sale_quantity CHECK (quantity_kg > 0),
                CONSTRAINT chk_harvest_sale_price CHECK (price_per_kg > 0),
                CONSTRAINT chk_harvest_sale_gross CHECK (
                    gross_amount_rwf = ROUND(quantity_kg * price_per_kg, 2)
                )
            )
        ]';
    END IF;

    SELECT COUNT(*)
    INTO l_index_count
    FROM user_indexes
    WHERE index_name = 'IDX_HARVEST_SALES_HARVEST';

    IF l_index_count = 0 THEN
        EXECUTE IMMEDIATE
            'CREATE INDEX idx_harvest_sales_harvest ' ||
            'ON harvest_sales (harvest_id, sold_at)';
    END IF;
END;
/

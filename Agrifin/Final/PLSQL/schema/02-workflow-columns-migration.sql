-- Additive, rerunnable migration for an existing AgriFin schema created
-- before the application workflow. Run as the AgriFin schema owner.
DECLARE
    l_constraint_count PLS_INTEGER;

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
END;
/

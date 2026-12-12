-- Run as CONFLICT_MONITOR after scripts 10 and 13.
-- Foreign keys protect country-linked audit history. Oracle DDL commits;
-- if the second addition fails, the first may already be present.
SET SERVEROUTPUT ON;
DECLARE
    l_country_orphans NUMBER;
    l_regional_orphans NUMBER;
    l_existing NUMBER;
BEGIN
    SELECT COUNT(*) INTO l_country_orphans FROM threshold_audit a
    WHERE NOT EXISTS (SELECT 1 FROM countries c WHERE c.country_id = a.country_id);
    SELECT COUNT(*) INTO l_regional_orphans FROM regional_threshold_audit a
    WHERE NOT EXISTS (SELECT 1 FROM countries c WHERE c.country_id = a.country_id);
    IF l_country_orphans > 0 OR l_regional_orphans > 0 THEN
        RAISE_APPLICATION_ERROR(-20701, 'Cannot add audit relationships: orphan country references exist.');
    END IF;
    SELECT COUNT(*) INTO l_existing FROM user_constraints
    WHERE constraint_name = 'THRESHOLD_AUDIT_COUNTRY_FK';
    IF l_existing = 0 THEN
        EXECUTE IMMEDIATE 'ALTER TABLE threshold_audit ADD CONSTRAINT threshold_audit_country_fk FOREIGN KEY (country_id) REFERENCES countries(country_id)';
    END IF;
    SELECT COUNT(*) INTO l_existing FROM user_constraints
    WHERE constraint_name = 'REGIONAL_THRESHOLD_AUDIT_COUNTRY_FK';
    IF l_existing = 0 THEN
        EXECUTE IMMEDIATE 'ALTER TABLE regional_threshold_audit ADD CONSTRAINT regional_threshold_audit_country_fk FOREIGN KEY (country_id) REFERENCES countries(country_id)';
    END IF;
    DBMS_OUTPUT.PUT_LINE('Audit relationship setup completed. Check both constraints below are ENABLED and VALIDATED.');
END;
/
SELECT constraint_name, table_name, status, validated
FROM user_constraints
WHERE constraint_name IN ('THRESHOLD_AUDIT_COUNTRY_FK', 'REGIONAL_THRESHOLD_AUDIT_COUNTRY_FK')
ORDER BY table_name;

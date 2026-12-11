-- Run as a DBA after 04-ai-read-only-views.sql.
-- The AI role must receive SELECT only on curated aggregate/safe views.
DECLARE
    l_role_count PLS_INTEGER;
BEGIN
    SELECT COUNT(*)
    INTO l_role_count
    FROM dba_roles
    WHERE role = 'AGRIFIN_AI_READONLY';

    IF l_role_count = 0 THEN
        EXECUTE IMMEDIATE 'CREATE ROLE agrifin_ai_readonly';
    END IF;

    FOR existing_grant IN (
        SELECT DISTINCT grantee, table_name
        FROM dba_tab_privs
        WHERE owner = 'LECTURER'
          AND grantee IN ('AGRIFIN_AI_READONLY', 'AI_ANALYST')
    ) LOOP
        EXECUTE IMMEDIATE
            'REVOKE ALL ON LECTURER.' ||
            DBMS_ASSERT.SIMPLE_SQL_NAME(existing_grant.table_name) ||
            ' FROM ' ||
            DBMS_ASSERT.SIMPLE_SQL_NAME(existing_grant.grantee);
    END LOOP;
END;
/

GRANT SELECT ON LECTURER.V_AI_BUSINESS_RULES TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.V_AI_DISTRICT_LOAN_PORTFOLIO TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.V_AI_FARMER_ELIGIBILITY TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.V_AI_FOOD_PRICES TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.V_AI_MARKETS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.V_AI_MARKET_INTELLIGENCE TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.V_AI_MAIZE_PREDICTIONS TO agrifin_ai_readonly;
GRANT SELECT ON LECTURER.V_AI_SCREENING_SUMMARY TO agrifin_ai_readonly;

-- Separately, create a dedicated account with a securely set password, then:
-- The account must exist before these grants are run.
GRANT CREATE SESSION TO AI_ANALYST;
GRANT AGRIFIN_AI_READONLY TO AI_ANALYST;

-- Do not grant the account direct object privileges, DML, DDL, or other roles.

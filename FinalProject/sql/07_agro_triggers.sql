-- ============================================================
-- Rwanda AgroConnect
-- File: 07_agro_triggers.sql
-- Purpose: Audit INSERT, UPDATE, and DELETE operations
--          on AGRO_MARKET_PRICES.
-- ============================================================

CREATE OR REPLACE TRIGGER TRG_AGRO_PRICE_AUDIT
AFTER INSERT OR UPDATE OR DELETE
ON AGRO_MARKET_PRICES
FOR EACH ROW
DECLARE
    V_ACTION_TYPE VARCHAR2(10);
    V_RECORD_ID NUMBER;
    V_DESCRIPTION VARCHAR2(1000);
BEGIN
    IF INSERTING THEN
        V_ACTION_TYPE := 'INSERT';
        V_RECORD_ID := :NEW.PRICE_ID;

        V_DESCRIPTION :=
            'New market price inserted. Market ID=' ||
            :NEW.MARKET_ID ||
            ', Product ID=' || :NEW.PRODUCT_ID ||
            ', Price Date=' ||
            TO_CHAR(:NEW.PRICE_DATE, 'YYYY-MM-DD') ||
            ', Closing Price=' ||
            NVL(TO_CHAR(:NEW.CLOSE_PRICE), 'NULL');

    ELSIF UPDATING THEN
        V_ACTION_TYPE := 'UPDATE';
        V_RECORD_ID := :NEW.PRICE_ID;

        V_DESCRIPTION :=
            'Market price updated. Old Closing Price=' ||
            NVL(TO_CHAR(:OLD.CLOSE_PRICE), 'NULL') ||
            ', New Closing Price=' ||
            NVL(TO_CHAR(:NEW.CLOSE_PRICE), 'NULL') ||
            ', Market ID=' || :NEW.MARKET_ID ||
            ', Product ID=' || :NEW.PRODUCT_ID;

    ELSIF DELETING THEN
        V_ACTION_TYPE := 'DELETE';
        V_RECORD_ID := :OLD.PRICE_ID;

        V_DESCRIPTION :=
            'Market price deleted. Market ID=' ||
            :OLD.MARKET_ID ||
            ', Product ID=' || :OLD.PRODUCT_ID ||
            ', Closing Price=' ||
            NVL(TO_CHAR(:OLD.CLOSE_PRICE), 'NULL');
    END IF;

    INSERT INTO AGRO_AUDIT_LOG (
        ACTION_TYPE,
        TABLE_AFFECTED,
        RECORD_ID,
        ACTION_DESCRIPTION,
        IP_ADDRESS
    )
    VALUES (
        V_ACTION_TYPE,
        'AGRO_MARKET_PRICES',
        V_RECORD_ID,
        V_DESCRIPTION,
        SYS_CONTEXT('USERENV', 'IP_ADDRESS')
    );
END;
/

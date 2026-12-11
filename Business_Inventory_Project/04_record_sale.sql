CREATE OR REPLACE PROCEDURE RECORD_SALE (
    P_PRODUCT_ID     IN NUMBER,
    P_QUANTITY       IN NUMBER,
    P_USER_ID        IN NUMBER   DEFAULT NULL,
    P_CUSTOMER_ID    IN NUMBER   DEFAULT NULL,
    P_PAYMENT_METHOD IN VARCHAR2 DEFAULT 'Cash'
)
AS
    V_PRICE        NUMBER(10,2);
    V_STOCK        NUMBER;
    V_NEW_STOCK    NUMBER;
    V_SALE_ID      NUMBER;
    V_TOTAL_AMOUNT NUMBER(10,2);
BEGIN
    IF P_QUANTITY <= 0 THEN
        RAISE_APPLICATION_ERROR(
            -20001,
            'Quantity must be greater than zero.'
        );
    END IF;

    SELECT PRICE, QUANTITY
    INTO V_PRICE, V_STOCK
    FROM PRODUCTS
    WHERE PRODUCT_ID = P_PRODUCT_ID
    FOR UPDATE;

    IF V_STOCK < P_QUANTITY THEN
        RAISE_APPLICATION_ERROR(
            -20002,
            'Not enough stock available. Available: ' || V_STOCK
        );
    END IF;

    V_SALE_ID      := SALE_SEQ.NEXTVAL;
    V_TOTAL_AMOUNT := V_PRICE * P_QUANTITY;
    V_NEW_STOCK    := V_STOCK - P_QUANTITY;

    -- Insert sale header (uncomment USER_ID / CUSTOMER_ID if added to SALES)
    INSERT INTO SALES (
        SALE_ID, SALE_DATE, TOTAL_AMOUNT
    )
    VALUES (
        V_SALE_ID, SYSDATE, V_TOTAL_AMOUNT
    );

    -- Insert sale line detail
    INSERT INTO SALE_DETAILS (
        DETAIL_ID, SALE_ID, PRODUCT_ID,
        QUANTITY_SOLD, UNIT_PRICE
    )
    VALUES (
        SALE_DETAIL_SEQ.NEXTVAL,
        V_SALE_ID,
        P_PRODUCT_ID,
        P_QUANTITY,
        V_PRICE
    );

    -- Reduce available stock
    UPDATE PRODUCTS
    SET QUANTITY = V_NEW_STOCK
    WHERE PRODUCT_ID = P_PRODUCT_ID;

    -- Record stock movement history
    INSERT INTO STOCK_HISTORY (
        HISTORY_ID, PRODUCT_ID,
        CHANGE_TYPE, QUANTITY_CHANGED
    )
    VALUES (
        STOCK_HISTORY_SEQ.NEXTVAL,
        P_PRODUCT_ID,
        'SALE',
        P_QUANTITY
    );

    -- Record payment in PAYMENTS table (using PAYMENT_SEQ if created)
    INSERT INTO PAYMENTS (
        PAYMENT_ID, SALE_ID, PAYMENT_DATE,
        AMOUNT_PAID, PAYMENT_METHOD
    )
    VALUES (
        PAYMENT_SEQ.NEXTVAL,
        V_SALE_ID,
        SYSDATE,
        V_TOTAL_AMOUNT,
        P_PAYMENT_METHOD
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Sale recorded successfully. Sale ID: ' || V_SALE_ID);

    -- Early warning alerts based on your project proposal
    IF V_NEW_STOCK = 0 THEN
        DBMS_OUTPUT.PUT_LINE('ALERT: Product ' || P_PRODUCT_ID || ' is now OUT OF STOCK (0).');
    ELSIF V_NEW_STOCK BETWEEN 1 AND 5 THEN
        DBMS_OUTPUT.PUT_LINE('ALERT: Product ' || P_PRODUCT_ID || ' is LOW ON STOCK (' || V_NEW_STOCK || ' left).');
    END IF;

EXCEPTION
    WHEN NO_DATA_FOUND THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(
            -20003,
            'Product ID does not exist.'
        );

    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/



SET SERVEROUTPUT ON;
EXEC RECORD_SALE(4, 1);



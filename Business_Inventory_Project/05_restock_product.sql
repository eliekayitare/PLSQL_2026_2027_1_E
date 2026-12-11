CREATE OR REPLACE PROCEDURE RESTOCK_PRODUCT (
    P_PRODUCT_ID IN NUMBER,
    P_QUANTITY   IN NUMBER
)
AS
    V_NEW_STOCK NUMBER;
BEGIN
    IF P_QUANTITY <= 0 THEN
        RAISE_APPLICATION_ERROR(
            -20004,
            'Restock quantity must be greater than zero.'
        );
    END IF;

    UPDATE PRODUCTS
    SET QUANTITY = QUANTITY + P_QUANTITY
    WHERE PRODUCT_ID = P_PRODUCT_ID
    RETURNING QUANTITY INTO V_NEW_STOCK;

    IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(
            -20005,
            'Product ID does not exist.'
        );
    END IF;

    INSERT INTO STOCK_HISTORY (
        HISTORY_ID,
        PRODUCT_ID,
        CHANGE_TYPE,
        QUANTITY_CHANGED
    )
    VALUES (
        STOCK_HISTORY_SEQ.NEXTVAL,
        P_PRODUCT_ID,
        'STOCK_IN',
        P_QUANTITY
    );

    COMMIT;

    DBMS_OUTPUT.PUT_LINE('Product restocked successfully. New stock: ' || V_NEW_STOCK);

EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        RAISE;
END;
/
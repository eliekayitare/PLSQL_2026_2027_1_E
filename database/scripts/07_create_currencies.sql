/*
    Project: Global Commodity Price Prediction and Early Warning System
    Author: Manzi Kevin
    Purpose: Create the CURRENCIES reference table
*/

CREATE TABLE currencies (
    currency_code VARCHAR2(3),
    currency_name VARCHAR2(100) NOT NULL,

    CONSTRAINT pk_currencies
        PRIMARY KEY (currency_code),

    CONSTRAINT ck_currencies_code
        CHECK (
            LENGTH(currency_code) = 3
            AND currency_code = UPPER(currency_code)
        )
);

-- Transform: small functions that turn raw text into clean
-- values. Used by the validate and load stages.


CREATE OR REPLACE PACKAGE pkg_transform AS
    -- Text without spaces at the start and end ('' -> NULL)
    FUNCTION clean_text(p_text IN VARCHAR2) RETURN VARCHAR2;

    -- TRUE if the text is empty or a valid number
    FUNCTION is_number(p_text IN VARCHAR2) RETURN BOOLEAN;

    -- Text -> number. Empty or not a number -> NULL.
    -- Missing stays missing: it never becomes 0.
    FUNCTION to_num(p_text IN VARCHAR2) RETURN NUMBER;
END pkg_transform;
/

CREATE OR REPLACE PACKAGE BODY pkg_transform AS

    FUNCTION clean_text(p_text IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN TRIM(p_text);
    END clean_text;

    FUNCTION is_number(p_text IN VARCHAR2) RETURN BOOLEAN IS
        v_number NUMBER;
    BEGIN
        IF TRIM(p_text) IS NULL THEN
            RETURN TRUE;                     -- empty is allowed
        END IF;
        v_number := TO_NUMBER(TRIM(p_text));
        RETURN TRUE;
    EXCEPTION
        WHEN VALUE_ERROR OR INVALID_NUMBER THEN
            RETURN FALSE;                    -- e.g. 'abc'
    END is_number;

    FUNCTION to_num(p_text IN VARCHAR2) RETURN NUMBER IS
    BEGIN
        RETURN TO_NUMBER(TRIM(p_text));
    EXCEPTION
        WHEN VALUE_ERROR OR INVALID_NUMBER THEN
            RETURN NULL;
    END to_num;

END pkg_transform;
/

-- Quick check 
ALTER SESSION SET NLS_NUMERIC_CHARACTERS = '.,';
SELECT pkg_transform.to_num(' 12.5 ') AS good,
       pkg_transform.to_num('abc')    AS bad,
       pkg_transform.to_num(NULL)     AS missing
FROM   dual;


-- VALIDATE: one function that looks at a raw row and says
-- what is wrong with it. NULL = the row is good.
-- The checks run in this order; the first problem found is
-- the reason. (Duplicates are caught later by the unique
-- constraint uq_harvest_plot while loading.)


CREATE OR REPLACE PACKAGE pkg_validate AS
    FUNCTION reject_reason(p_row IN raw_harvest%ROWTYPE) RETURN VARCHAR2;
END pkg_validate;
/

CREATE OR REPLACE PACKAGE BODY pkg_validate AS

    FUNCTION reject_reason(p_row IN raw_harvest%ROWTYPE) RETURN VARCHAR2 IS
        v_harvest NUMBER;
        v_loss    NUMBER;
    BEGIN
        -- 1. The keys that identify the row must be there
        IF TRIM(p_row.segment_id) IS NULL OR TRIM(p_row.s1q6) IS NULL
           OR TRIM(p_row.s2q1) IS NULL OR TRIM(p_row.s1q2) IS NULL
           OR TRIM(p_row.s2q4) IS NULL THEN
            RETURN 'MISSING_KEY';
        END IF;

        -- 2. A plot with no harvest answer has nothing to analyse
        IF TRIM(p_row.s2q22) IS NULL THEN
            RETURN 'NO_HARVEST_DATA';
        END IF;

        -- 3. Every quantity must be a number (or empty)
        IF NOT (pkg_transform.is_number(p_row.s2q2)
                AND pkg_transform.is_number(p_row.s2q21)
                AND pkg_transform.is_number(p_row.s2q22)
                AND pkg_transform.is_number(p_row.s2q26)
                AND pkg_transform.is_number(p_row.s2q29)
                AND pkg_transform.is_number(p_row.s2q36)
                AND pkg_transform.is_number(p_row.s2q39)
                AND pkg_transform.is_number(p_row.s2q45)
                AND pkg_transform.is_number(p_row.s2q46)
                AND pkg_transform.is_number(p_row.s2q47)
                AND pkg_transform.is_number(p_row.s2q48)
                AND pkg_transform.is_number(p_row.s2q49)
                AND pkg_transform.is_number(p_row.s2q50)) THEN
            RETURN 'BAD_NUMBER';
        END IF;

        -- 4. Only kilograms can be added up and compared
        IF NVL(TRIM(p_row.s2q19_1), '-') <> 'Kg' THEN
            RETURN 'UNIT_NOT_KG';
        END IF;

        -- 5. A plot must have an area above 0
        IF NVL(pkg_transform.to_num(p_row.s2q2), 0) <= 0 THEN
            RETURN 'BAD_AREA';
        END IF;

        -- 6. No quantity may be negative
        IF pkg_transform.to_num(p_row.s2q21) < 0
           OR pkg_transform.to_num(p_row.s2q22) < 0
           OR pkg_transform.to_num(p_row.s2q26) < 0
           OR pkg_transform.to_num(p_row.s2q29) < 0
           OR pkg_transform.to_num(p_row.s2q36) < 0
           OR pkg_transform.to_num(p_row.s2q39) < 0
           OR pkg_transform.to_num(p_row.s2q45) < 0
           OR pkg_transform.to_num(p_row.s2q46) < 0
           OR pkg_transform.to_num(p_row.s2q47) < 0
           OR pkg_transform.to_num(p_row.s2q48) < 0
           OR pkg_transform.to_num(p_row.s2q49) < 0
           OR pkg_transform.to_num(p_row.s2q50) < 0 THEN
            RETURN 'NEGATIVE_QTY';
        END IF;

        -- 7. You cannot lose more than you harvested
        v_harvest := pkg_transform.to_num(p_row.s2q22);
        v_loss    := pkg_transform.to_num(p_row.s2q39);
        IF v_loss > v_harvest THEN
            RETURN 'LOSS_ABOVE_HARVEST';
        END IF;

        RETURN NULL;                          -- the row is good
    END reject_reason;

END pkg_validate;
/

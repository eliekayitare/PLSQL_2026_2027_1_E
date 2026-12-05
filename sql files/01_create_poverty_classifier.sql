-- PURPOSE
-- Create a reusable function that classifies one household from its
-- consumption per adult-equivalent and the two poverty thresholds.
--
-- Run this script while connected as the EICV7 schema owner.
-- The default thresholds are the values repeated in the supplied poverty CSV.
--
-- CREATE OR REPLACE creates this function if it does not exist, or replaces
-- its previous definition if it already exists.
-- FUNCTION declares a named PL/SQL function that can be called from SQL.
CREATE OR REPLACE FUNCTION EICV7_CLASSIFY_POVERTY (
    -- IN means these are values supplied to the function by the caller.
    -- NUMBER is Oracle's numeric data type.
    -- Required input: household consumption per adult-equivalent at Jan 2024 prices.
    p_sol_jan IN NUMBER,

    -- Optional input: the regular poverty threshold.
    -- DEFAULT is used when the caller omits this argument.
    p_poverty_line IN NUMBER DEFAULT 560127,

    -- Optional input: the extreme-poverty threshold.
    -- It must not be greater than p_poverty_line.
    p_extreme_line IN NUMBER DEFAULT 356432
-- RETURN VARCHAR2 says the function gives back a text category.
-- DETERMINISTIC tells Oracle that the same inputs always produce the same output.
) RETURN VARCHAR2 DETERMINISTIC
-- IS starts the function body; a declaration section could go between IS and BEGIN.
IS
-- BEGIN starts the executable statements of the function.
BEGIN
    -- IF checks a condition. OR means any listed condition makes the test true.
    -- IS NULL tests whether an argument currently has no value.
    -- THEN starts the statements to run when the IF condition is true.
    IF p_poverty_line IS NULL
       OR p_extreme_line IS NULL
       OR p_poverty_line <= 0
       OR p_extreme_line < 0
       OR p_extreme_line > p_poverty_line
    THEN
        -- RAISE_APPLICATION_ERROR stops the function and returns a clear Oracle error.
        RAISE_APPLICATION_ERROR(
            -20001,
            'Poverty thresholds must be non-negative and the extreme line cannot exceed the poverty line.'
        );
    -- END IF closes the IF/THEN validation block.
    END IF;

    -- Missing consumption cannot be classified, so return UNKNOWN.
    IF p_sol_jan IS NULL THEN
        -- RETURN gives the caller the result and exits the function.
        RETURN 'UNKNOWN';
    END IF;

    -- Negative consumption is invalid input; report it rather than classifying it.
    IF p_sol_jan < 0 THEN
        RAISE_APPLICATION_ERROR(-20002, 'Consumption per adult-equivalent cannot be negative.');
    END IF;

    -- Compare consumption to the extreme-poverty threshold first.
    IF p_sol_jan < p_extreme_line THEN
        RETURN 'EXTREME_POOR';
    -- ELSIF checks another condition if the preceding IF condition was false.
    ELSIF p_sol_jan < p_poverty_line THEN
        RETURN 'POOR';
    -- ELSE handles the remaining case: consumption is at or above the poverty line.
    ELSE
        RETURN 'NON_POOR';
    END IF;
-- END closes the function body. The slash on the next line sends the complete
-- CREATE FUNCTION statement to SQL*Plus/SQLcl for compilation.
END;
/

-- SHOW ERRORS displays any Oracle compilation errors for this function.
SHOW ERRORS FUNCTION EICV7_CLASSIFY_POVERTY;

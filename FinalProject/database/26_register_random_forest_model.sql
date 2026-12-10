
-- ============================================================
-- NTAIMS: Register Random Forest Machine Learning Model
-- Model: Random Forest
-- Version: 1.0
-- Purpose: Register or update the trained model in ML_MODELS.
-- ============================================================

SET SERVEROUTPUT ON;

-- Ask for the location of the trained model file.
ACCEPT model_file_path CHAR PROMPT 'Enter full path to random_forest_model.joblib: '

MERGE INTO ML_MODELS target
USING (
    SELECT
        'Random Forest' AS MODEL_NAME,
        '1.0' AS MODEL_VERSION
    FROM DUAL
) source
ON (
    target.MODEL_NAME = source.MODEL_NAME
    AND target.MODEL_VERSION = source.MODEL_VERSION
)
WHEN MATCHED THEN
    UPDATE SET
        target.MODEL_PATH = '&&model_file_path',
        target.ACCURACY = 0.999364,
        target.PRECISION_SCORE = 0.996431,
        target.RECALL_SCORE = 0.996499,
        target.F1_SCORE = 0.996465,
        target.MODEL_STATUS = 'DEVELOPMENT'
WHEN NOT MATCHED THEN
    INSERT (
        MODEL_NAME,
        MODEL_VERSION,
        TRAINING_DATE,
        MODEL_PATH,
        ACCURACY,
        PRECISION_SCORE,
        RECALL_SCORE,
        F1_SCORE,
        MODEL_STATUS
    )
    VALUES (
        'Random Forest',
        '1.0',
        SYSTIMESTAMP,
        '&&model_file_path',
        0.999364,
        0.996431,
        0.996499,
        0.996465,
        'DEVELOPMENT'
    );

COMMIT;

-- Verify model registration.
SELECT
    MODEL_ID,
    MODEL_NAME,
    MODEL_VERSION,
    MODEL_PATH,
    ACCURACY,
    PRECISION_SCORE,
    RECALL_SCORE,
    F1_SCORE,
    MODEL_STATUS
FROM ML_MODELS
WHERE MODEL_NAME = 'Random Forest'
AND MODEL_VERSION = '1.0';

UNDEFINE model_file_path;

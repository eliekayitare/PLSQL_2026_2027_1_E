
-- The models (Linear Regression, Random Forest, Gradient
-- Boosting) are trained and compared in
-- prediction/prediction.ipynb. The website uses the best one
-- to estimate the loss of each new record and passes the
-- estimate to pkg_records.add_harvest.
--
-- This package is the BACKUP used inside the database, when no
-- model estimate is given (e.g. a record added from SQL):
--   estimate = harvest x the crop's loss rate (from loss_rates).
-- The notebook fills loss_rates and prediction_eval.


CREATE OR REPLACE PACKAGE pkg_prediction AS
    c_backup_method CONSTANT VARCHAR2(30) := 'CROP_RATE';

    -- Estimated loss (kg) from the crop's loss rate; NULL if no harvest
    FUNCTION predict_loss(p_crop_id    IN NUMBER,
                          p_harvest_kg IN NUMBER) RETURN NUMBER;
END pkg_prediction;
/

CREATE OR REPLACE PACKAGE BODY pkg_prediction AS

    FUNCTION predict_loss(p_crop_id    IN NUMBER,
                          p_harvest_kg IN NUMBER) RETURN NUMBER IS
        v_crop_rate    NUMBER;
        v_average_rate NUMBER;
    BEGIN
        IF p_harvest_kg IS NULL THEN
            RETURN NULL;                      -- nothing to estimate from
        END IF;

        -- MAX() gives NULL instead of an error when no rate exists
        SELECT MAX(loss_rate) INTO v_crop_rate
        FROM   loss_rates WHERE crop_id = p_crop_id;
        SELECT AVG(loss_rate) INTO v_average_rate
        FROM   loss_rates;                    -- for a crop never seen

        RETURN ROUND(p_harvest_kg * COALESCE(v_crop_rate, v_average_rate, 0), 2);
    END predict_loss;

END pkg_prediction;
/

-- After running the notebook: the comparison and one backup estimate
SELECT * FROM prediction_eval ORDER BY mae_kg;

SELECT pkg_prediction.predict_loss(crop_id, 900) AS estimated_kg
FROM   crops WHERE crop_name = 'Maize';


SELECT * FROM prediction_eval ORDER BY mae_kg;
SELECT pkg_prediction.predict_loss(crop_id, 900) AS estimated_kg
FROM   crops WHERE crop_name = 'Maize';
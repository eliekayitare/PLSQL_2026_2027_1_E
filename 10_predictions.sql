-- =====================================================================
-- AIRSURE - 2 PREDICTIVE METHODS (10_predictions.sql)
-- =====================================================================

-- Methode 1 : Moyenne Mobile Simple (SMA) sur les lectures recentes
CREATE OR REPLACE PROCEDURE sp_predict_moving_avg (
    p_target_date IN DATE DEFAULT TRUNC(SYSDATE) + 1,
    p_window_n    IN NUMBER DEFAULT 7
)
IS
    v_count NUMBER := 0;
BEGIN
    DELETE FROM air_predictions
    WHERE  model_name = 'MOVING_AVG_SMA'
      AND  TRUNC(target_date) = TRUNC(p_target_date);

    FOR rec IN (
        SELECT z.zone_id,
               ar.pollutant_id,
               p.warn_threshold,
               p.crit_threshold,
               ROUND(AVG(sub.measured_val), 2) AS avg_val,
               ROUND(AVG(ABS(sub.measured_val - sub.zone_avg)), 2) AS est_mae
        FROM   (
            SELECT s.zone_id,
                   r.pollutant_id,
                   r.measured_val,
                   AVG(r.measured_val) OVER (PARTITION BY s.zone_id, r.pollutant_id) AS zone_avg,
                   ROW_NUMBER() OVER (
                       PARTITION BY s.zone_id, r.pollutant_id
                       ORDER BY r.measured_at DESC, r.reading_id DESC
                   ) AS rn
            FROM   air_readings r
            JOIN   stations s ON s.station_id = r.station_id
            WHERE  r.status IN ('APPROVED', 'PENDING_REVIEW')
        ) sub
        JOIN   zones z ON z.zone_id = sub.zone_id
        JOIN   pollutants p ON p.pollutant_id = sub.pollutant_id
        JOIN   air_readings ar ON ar.pollutant_id = sub.pollutant_id
        WHERE  sub.rn <= p_window_n
        GROUP BY z.zone_id, ar.pollutant_id, p.warn_threshold, p.crit_threshold
    ) LOOP
        INSERT INTO air_predictions (
            prediction_id,
            zone_id,
            pollutant_id,
            target_date,
            model_name,
            predicted_val,
            mae_score,
            risk_flag,
            generated_at
        ) VALUES (
            seq_air_predictions.NEXTVAL,
            rec.zone_id,
            rec.pollutant_id,
            TRUNC(p_target_date),
            'MOVING_AVG_SMA',
            GREATEST(0, rec.avg_val),
            NVL(rec.est_mae, 0),
            CASE
                WHEN rec.avg_val >= rec.crit_threshold THEN 'HIGH_RISK'
                WHEN rec.avg_val >= rec.warn_threshold THEN 'ELEVATED'
                ELSE 'NORMAL'
            END,
            SYSDATE
        );
        v_count := v_count + 1;
    END LOOP;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('MOVING_AVG_SMA predictions inserted: ' || v_count);
END;
/

-- Methode 2 : Lissage Exponentiel / Tendance Recente (EMA + ajustement de pente)
CREATE OR REPLACE PROCEDURE sp_predict_trend_ema (
    p_target_date IN DATE DEFAULT TRUNC(SYSDATE) + 1,
    p_alpha       IN NUMBER DEFAULT 0.4
)
IS
    v_ema       NUMBER;
    v_prev_ema  NUMBER;
    v_delta     NUMBER;
    v_pred      NUMBER;
    v_abs_err   NUMBER;
    v_mae_sum   NUMBER;
    v_mae_cnt   NUMBER;
    v_count     NUMBER := 0;
BEGIN
    DELETE FROM air_predictions
    WHERE  model_name = 'TREND_EMA'
      AND  TRUNC(target_date) = TRUNC(p_target_date);

    FOR pair IN (
        SELECT DISTINCT s.zone_id, r.pollutant_id, p.warn_threshold, p.crit_threshold
        FROM   air_readings r
        JOIN   stations s ON s.station_id = r.station_id
        JOIN   pollutants p ON p.pollutant_id = r.pollutant_id
        WHERE  r.status IN ('APPROVED', 'PENDING_REVIEW')
    ) LOOP
        v_ema     := NULL;
        v_delta   := 0;
        v_mae_sum := 0;
        v_mae_cnt := 0;

        FOR rd IN (
            SELECT r.measured_val
            FROM   air_readings r
            JOIN   stations s ON s.station_id = r.station_id
            WHERE  s.zone_id = pair.zone_id
              AND  r.pollutant_id = pair.pollutant_id
              AND  r.status IN ('APPROVED', 'PENDING_REVIEW')
            ORDER BY r.measured_at ASC, r.reading_id ASC
        ) LOOP
            IF v_ema IS NULL THEN
                v_ema := rd.measured_val;
            ELSE
                v_prev_ema := v_ema;
                v_abs_err  := ABS(rd.measured_val - v_prev_ema);
                v_mae_sum  := v_mae_sum + v_abs_err;
                v_mae_cnt  := v_mae_cnt + 1;
                v_ema      := (p_alpha * rd.measured_val) + ((1 - p_alpha) * v_prev_ema);
                v_delta    := (0.3 * (v_ema - v_prev_ema)) + (0.7 * v_delta);
            END IF;
        END LOOP;

        v_pred := ROUND(GREATEST(0, NVL(v_ema, 0) + v_delta), 2);

        INSERT INTO air_predictions (
            prediction_id,
            zone_id,
            pollutant_id,
            target_date,
            model_name,
            predicted_val,
            mae_score,
            risk_flag,
            generated_at
        ) VALUES (
            seq_air_predictions.NEXTVAL,
            pair.zone_id,
            pair.pollutant_id,
            TRUNC(p_target_date),
            'TREND_EMA',
            v_pred,
            CASE WHEN v_mae_cnt > 0 THEN ROUND(v_mae_sum / v_mae_cnt, 2) ELSE 0 END,
            CASE
                WHEN v_pred >= pair.crit_threshold THEN 'HIGH_RISK'
                WHEN v_pred >= pair.warn_threshold THEN 'ELEVATED'
                ELSE 'NORMAL'
            END,
            SYSDATE
        );
        v_count := v_count + 1;
    END LOOP;

    COMMIT;
    DBMS_OUTPUT.PUT_LINE('TREND_EMA predictions inserted: ' || v_count);
END;
/

-- Execution des 2 methodes et verification dans AIR_PREDICTIONS
SET SERVEROUTPUT ON;
BEGIN
    sp_predict_moving_avg(TRUNC(SYSDATE) + 1, 7);
    sp_predict_trend_ema(TRUNC(SYSDATE) + 1, 0.4);
END;
/

SELECT prediction_id,
       zone_id,
       pollutant_id,
       target_date,
       model_name,
       predicted_val,
       mae_score,
       risk_flag
FROM   air_predictions
ORDER  BY prediction_id DESC;
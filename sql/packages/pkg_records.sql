
-- What users DO in the system. Every procedure first checks
-- the rules (pkg_rules), then saves. The caller commits
-- (the website after each action; you in SQL Developer).
--   add_harvest  : a farmer records a harvest (and its loss);
--                  the loss estimate is saved: the model's
--                  (sent by the website) or the backup crop rate
--   close_alert  : an officer closes a loss alert
--   add_note     : an officer adds advice to a harvest record
--   add_crop     : an admin adds a crop (reference data)


CREATE OR REPLACE PACKAGE pkg_records AS
    PROCEDURE add_harvest(p_user_id        IN  NUMBER,
                          p_district_id    IN  NUMBER,
                          p_crop_id        IN  NUMBER,
                          p_plot_no        IN  NUMBER,
                          p_plot_area_sqm  IN  NUMBER,
                          p_harvest_kg     IN  NUMBER,
                          p_loss_kg        IN  NUMBER,
                          p_record_id      OUT NUMBER,
                          p_estimate_kg    OUT NUMBER,
                          p_model_kg       IN  NUMBER   DEFAULT NULL,
                          p_model_name     IN  VARCHAR2 DEFAULT NULL);

    PROCEDURE close_alert(p_user_id IN NUMBER, p_alert_id IN NUMBER);

    PROCEDURE add_note(p_user_id   IN  NUMBER,
                       p_record_id IN  NUMBER,
                       p_note      IN  VARCHAR2,
                       p_note_id   OUT NUMBER);

    PROCEDURE add_crop(p_user_id     IN  NUMBER,
                       p_crop_name   IN  VARCHAR2,
                       p_category_id IN  NUMBER,
                       p_crop_id     OUT NUMBER);
END pkg_records;
/

CREATE OR REPLACE PACKAGE BODY pkg_records AS

    PROCEDURE add_harvest(p_user_id        IN  NUMBER,
                          p_district_id    IN  NUMBER,
                          p_crop_id        IN  NUMBER,
                          p_plot_no        IN  NUMBER,
                          p_plot_area_sqm  IN  NUMBER,
                          p_harvest_kg     IN  NUMBER,
                          p_loss_kg        IN  NUMBER,
                          p_record_id      OUT NUMBER,
                          p_estimate_kg    OUT NUMBER,
                          p_model_kg       IN  NUMBER   DEFAULT NULL,
                          p_model_name     IN  VARCHAR2 DEFAULT NULL) IS
        v_found  NUMBER;
        v_method loss_predictions.method%TYPE;
    BEGIN
        -- R1 + R2: active user whose role may add a harvest
        pkg_rules.check_access(p_user_id, 'ADD_HARVEST');

        -- R4: required values
        pkg_rules.check_required(p_district_id, 'District');
        pkg_rules.check_required(p_crop_id, 'Crop');
        pkg_rules.check_required(p_plot_no, 'Plot number');
        pkg_rules.check_required(p_plot_area_sqm, 'Plot area');

        -- The district and crop must exist
        SELECT COUNT(*) INTO v_found FROM districts WHERE district_id = p_district_id;
        IF v_found = 0 THEN
            RAISE_APPLICATION_ERROR(-20007, 'Unknown district ' || p_district_id || '.');
        END IF;
        SELECT COUNT(*) INTO v_found FROM crops WHERE crop_id = p_crop_id;
        IF v_found = 0 THEN
            RAISE_APPLICATION_ERROR(-20007, 'Unknown crop ' || p_crop_id || '.');
        END IF;

        -- R7, R3, R6: area, no negative values, loss <= harvest
        IF p_plot_area_sqm <= 0 THEN
            RAISE_APPLICATION_ERROR(-20008, 'Plot area must be above 0.');
        END IF;
        pkg_rules.check_quantity(p_harvest_kg, 'Harvest');
        pkg_rules.check_quantity(p_loss_kg, 'Loss');
        IF p_loss_kg > p_harvest_kg THEN
            RAISE_APPLICATION_ERROR(-20006, 'Loss (' || p_loss_kg
                || ' kg) cannot be more than the harvest (' || p_harvest_kg || ' kg).');
        END IF;

        -- Save the harvest. App rows: segment 0, farmer = the user
        BEGIN
            INSERT INTO harvest_records
                (segment_id, farmer_no, plot_no, district_id, crop_id,
                 plot_area_sqm, plot_harvest_kg, crop_harvest_kg, entered_by)
            VALUES (0, p_user_id, p_plot_no, p_district_id, p_crop_id,
                    p_plot_area_sqm, p_harvest_kg, p_harvest_kg, p_user_id)
            RETURNING record_id INTO p_record_id;
        EXCEPTION
            WHEN DUP_VAL_ON_INDEX THEN                      -- R5
                RAISE_APPLICATION_ERROR(-20005, 'You already have plot '
                    || p_plot_no || ' with this crop.');
        END;

        -- Save the reported loss (the alert trigger checks it)
        IF p_loss_kg IS NOT NULL THEN
            INSERT INTO loss_records (record_id, total_loss_kg)
            VALUES (p_record_id, p_loss_kg);
        END IF;

        -- The estimate: the model's (from the website), else the
        -- backup crop rate. Saved so it can be compared later.
        IF p_model_kg IS NOT NULL THEN
            p_estimate_kg := ROUND(GREATEST(p_model_kg, 0), 2);
            v_method      := NVL(p_model_name, 'MODEL');
        ELSE
            p_estimate_kg := pkg_prediction.predict_loss(p_crop_id, p_harvest_kg);
            v_method      := pkg_prediction.c_backup_method;
        END IF;
        IF p_estimate_kg IS NOT NULL THEN
            INSERT INTO loss_predictions (record_id, predicted_loss_kg, method)
            VALUES (p_record_id, p_estimate_kg, v_method);
        END IF;

        DBMS_OUTPUT.PUT_LINE('Harvest saved (record ' || p_record_id
            || '). Estimated loss: ' || NVL(TO_CHAR(p_estimate_kg), '-')
            || ' kg (' || v_method || ').');
    END add_harvest;

    PROCEDURE close_alert(p_user_id IN NUMBER, p_alert_id IN NUMBER) IS
    BEGIN
        pkg_rules.check_access(p_user_id, 'CLOSE_ALERT');

        UPDATE loss_alerts
        SET    status = 'CLOSED', closed_by = p_user_id
        WHERE  alert_id = p_alert_id AND status = 'OPEN';

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20007,
                'Alert ' || p_alert_id || ' does not exist or is already closed.');
        END IF;
        DBMS_OUTPUT.PUT_LINE('Alert ' || p_alert_id || ' closed.');
    END close_alert;

    PROCEDURE add_note(p_user_id   IN  NUMBER,
                       p_record_id IN  NUMBER,
                       p_note      IN  VARCHAR2,
                       p_note_id   OUT NUMBER) IS
        v_found NUMBER;
    BEGIN
        -- Rule 9: only an active officer may add advice
        pkg_rules.check_access(p_user_id, 'ADD_ADVICE');
        pkg_rules.check_required(p_record_id, 'Record');
        pkg_rules.check_required(p_note, 'Advice note');

        SELECT COUNT(*) INTO v_found
        FROM   harvest_records WHERE record_id = p_record_id;
        IF v_found = 0 THEN
            RAISE_APPLICATION_ERROR(-20007,
                'Record ' || p_record_id || ' does not exist.');
        END IF;

        INSERT INTO advisory_notes (record_id, officer_id, note_text)
        VALUES (p_record_id, p_user_id, TRIM(p_note))
        RETURNING note_id INTO p_note_id;
        DBMS_OUTPUT.PUT_LINE('Advice ' || p_note_id || ' added to record '
            || p_record_id || '.');
    END add_note;

    PROCEDURE add_crop(p_user_id     IN  NUMBER,
                       p_crop_name   IN  VARCHAR2,
                       p_category_id IN  NUMBER,
                       p_crop_id     OUT NUMBER) IS
    BEGIN
        -- Only an active admin manages reference data
        pkg_rules.check_access(p_user_id, 'MANAGE_DATA');
        pkg_rules.check_required(p_crop_name, 'Crop name');
        pkg_rules.check_required(p_category_id, 'Category');

        INSERT INTO crops (crop_name, category_id)
        VALUES (TRIM(p_crop_name), p_category_id)
        RETURNING crop_id INTO p_crop_id;
        DBMS_OUTPUT.PUT_LINE('Crop ' || TRIM(p_crop_name) || ' added.');
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN              -- crop names are unique
            RAISE_APPLICATION_ERROR(-20005,
                'Crop ' || TRIM(p_crop_name) || ' already exists.');
    END add_crop;

END pkg_records;
/

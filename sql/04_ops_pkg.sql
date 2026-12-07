SET DEFINE OFF
-- =====================================================================
-- File    : 04_ops_pkg.sql
-- Purpose : Business rules of the proposal, enforced in PL/SQL.
--
--  BR1  Only ACTIVE users whose ROLE allows the action may perform it
--       (agri_security_pkg.verify_access is the first line of every procedure)
--  BR2  A production record must reference an existing farmer, plot and crop,
--       and the plot must belong to that farmer
--  BR3  Harvest quantity and plot area must be positive
--  BR4  Harvest date cannot be before planting date (or in the future)
--  BR5  Losses cannot exceed the harvested quantity
--  BR6  Quantity sold + quantity lost cannot exceed the harvest
--  BR7  A loss rate above 20% automatically creates an alert (trigger)
--  BR8  Only PENDING or FLAGGED records can be verified / rejected,
--       and rejected records cannot receive post-harvest events
-- =====================================================================
CREATE OR REPLACE PACKAGE agri_ops_pkg AS

    e_farmer_not_found  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_farmer_not_found,  -20010);
    e_plot_invalid      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_plot_invalid,      -20011);
    e_crop_invalid      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_crop_invalid,      -20012);
    e_not_positive      EXCEPTION;  PRAGMA EXCEPTION_INIT(e_not_positive,      -20013);
    e_bad_dates         EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_dates,         -20014);
    e_loss_too_high     EXCEPTION;  PRAGMA EXCEPTION_INIT(e_loss_too_high,     -20015);
    e_sold_lost_high    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_sold_lost_high,    -20016);
    e_over_allocated    EXCEPTION;  PRAGMA EXCEPTION_INIT(e_over_allocated,    -20017);
    e_event_date        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_event_date,        -20018);
    e_bad_status        EXCEPTION;  PRAGMA EXCEPTION_INIT(e_bad_status,        -20019);
    e_duplicate         EXCEPTION;  PRAGMA EXCEPTION_INIT(e_duplicate,         -20020);
    e_season_not_found  EXCEPTION;  PRAGMA EXCEPTION_INIT(e_season_not_found,  -20021);
    e_not_found         EXCEPTION;  PRAGMA EXCEPTION_INIT(e_not_found,         -20022);

    -- loss rate (%) of one production record
    FUNCTION loss_rate_pct(p_production_id IN NUMBER) RETURN NUMBER;
    -- kg still not sold / stored / lost
    FUNCTION unallocated_kg(p_production_id IN NUMBER) RETURN NUMBER;
    FUNCTION get_season_id(p_year IN NUMBER, p_code IN VARCHAR2) RETURN NUMBER;

    -- DATA_ENTRY actions
    PROCEDURE register_farmer(p_user_id IN NUMBER, p_national_id IN VARCHAR2, p_full_name IN VARCHAR2,
                              p_gender IN VARCHAR2, p_phone IN VARCHAR2, p_district IN VARCHAR2,
                              p_farmer_id OUT NUMBER);
    PROCEDURE register_plot(p_user_id IN NUMBER, p_farmer_id IN NUMBER, p_plot_code IN VARCHAR2,
                            p_area_ha IN NUMBER, p_plot_id OUT NUMBER);
    PROCEDURE record_production(p_user_id IN NUMBER, p_farmer_id IN NUMBER, p_plot_id IN NUMBER,
                                p_crop_name IN VARCHAR2, p_year IN NUMBER, p_season IN VARCHAR2,
                                p_planting_date IN DATE, p_harvest_date IN DATE,
                                p_harvest_qty_kg IN NUMBER, p_fertilizer_kg IN NUMBER DEFAULT 0,
                                p_production_id OUT NUMBER);
    PROCEDURE record_post_harvest(p_user_id IN NUMBER, p_production_id IN NUMBER, p_event_type IN VARCHAR2,
                                  p_quantity_kg IN NUMBER, p_event_date IN DATE,
                                  p_price_per_kg IN NUMBER DEFAULT NULL, p_loss_cause IN VARCHAR2 DEFAULT NULL,
                                  p_event_id OUT NUMBER);
    -- AGRI_OFFICER actions
    PROCEDURE verify_production(p_user_id IN NUMBER, p_production_id IN NUMBER, p_decision IN VARCHAR2);
    PROCEDURE review_alert(p_user_id IN NUMBER, p_alert_id IN NUMBER, p_new_status IN VARCHAR2, p_note IN VARCHAR2);
    -- ADMIN actions
    PROCEDURE add_crop(p_user_id IN NUMBER, p_crop_name IN VARCHAR2, p_category IN VARCHAR2,
                       p_max_yield_kg_ha IN NUMBER, p_crop_id OUT NUMBER);
    PROCEDURE add_crop_alias(p_user_id IN NUMBER, p_alias IN VARCHAR2, p_crop_name IN VARCHAR2);
END agri_ops_pkg;
/

CREATE OR REPLACE PACKAGE BODY agri_ops_pkg AS

    -- ---------------------------------------------------------- helpers
    FUNCTION get_season_id(p_year IN NUMBER, p_code IN VARCHAR2) RETURN NUMBER IS
        v_id seasons.season_id%TYPE;
    BEGIN
        SELECT season_id INTO v_id FROM seasons
         WHERE survey_year = p_year AND season_code = UPPER(TRIM(p_code));
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20021, 'Season ' || p_code || ' ' || p_year || ' does not exist in SEASONS.');
    END get_season_id;

    FUNCTION get_crop_id(p_crop_name IN VARCHAR2) RETURN NUMBER IS
        v_id crops.crop_id%TYPE;
    BEGIN
        SELECT crop_id INTO v_id FROM crops
         WHERE UPPER(crop_name) = UPPER(TRIM(p_crop_name)) AND is_active = 'Y';
        RETURN v_id;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20012, 'Crop "' || p_crop_name || '" does not exist or is not active.');
    END get_crop_id;

    FUNCTION loss_rate_pct(p_production_id IN NUMBER) RETURN NUMBER IS
        v_rate NUMBER;
    BEGIN
        SELECT ROUND(NVL(SUM(CASE WHEN e.event_type = 'LOSS' THEN e.quantity_kg END), 0)
                     / MAX(cp.harvest_qty_kg) * 100, 2)
          INTO v_rate
          FROM crop_production cp
          LEFT JOIN post_harvest_events e ON e.production_id = cp.production_id
         WHERE cp.production_id = p_production_id;
        RETURN v_rate;
    END loss_rate_pct;

    FUNCTION unallocated_kg(p_production_id IN NUMBER) RETURN NUMBER IS
        v_left NUMBER;
    BEGIN
        SELECT MAX(cp.harvest_qty_kg) - NVL(SUM(e.quantity_kg), 0)
          INTO v_left
          FROM crop_production cp
          LEFT JOIN post_harvest_events e ON e.production_id = cp.production_id
         WHERE cp.production_id = p_production_id;
        RETURN v_left;
    END unallocated_kg;

    -- ---------------------------------------------------------- DATA_ENTRY
    PROCEDURE register_farmer(p_user_id IN NUMBER, p_national_id IN VARCHAR2, p_full_name IN VARCHAR2,
                              p_gender IN VARCHAR2, p_phone IN VARCHAR2, p_district IN VARCHAR2,
                              p_farmer_id OUT NUMBER) IS
        v_district_id districts.district_id%TYPE;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'REGISTER_FARMER');

        IF NOT REGEXP_LIKE(TRIM(p_national_id), '^[0-9]{16}$') THEN
            RAISE_APPLICATION_ERROR(-20005, 'National ID must be exactly 16 digits (got "' || p_national_id || '").');
        END IF;
        IF UPPER(p_gender) NOT IN ('M','F') THEN
            RAISE_APPLICATION_ERROR(-20005, 'Gender must be M or F.');
        END IF;
        BEGIN
            SELECT district_id INTO v_district_id FROM districts
             WHERE UPPER(district_name) = UPPER(TRIM(p_district));
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20005, 'District "' || p_district || '" is not one of the 30 districts of Rwanda.');
        END;

        INSERT INTO farmers (national_id, full_name, gender, phone, district_id, registered_by)
        VALUES (TRIM(p_national_id), INITCAP(TRIM(p_full_name)), UPPER(p_gender), p_phone, v_district_id, p_user_id)
        RETURNING farmer_id INTO p_farmer_id;
        COMMIT;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20020, 'A farmer with national ID ' || p_national_id || ' is already registered.');
    END register_farmer;

    PROCEDURE register_plot(p_user_id IN NUMBER, p_farmer_id IN NUMBER, p_plot_code IN VARCHAR2,
                            p_area_ha IN NUMBER, p_plot_id OUT NUMBER) IS
        v_district_id farmers.district_id%TYPE;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'REGISTER_PLOT');

        BEGIN
            SELECT district_id INTO v_district_id FROM farmers WHERE farmer_id = p_farmer_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20010, 'BR2 violated: farmer id ' || p_farmer_id || ' does not exist.');
        END;
        IF p_area_ha IS NULL OR p_area_ha <= 0 THEN
            RAISE_APPLICATION_ERROR(-20013, 'BR3 violated: plot area must be greater than 0 ha (got ' || NVL(TO_CHAR(p_area_ha), 'NULL') || ').');
        END IF;

        INSERT INTO plots (plot_code, farmer_id, district_id, area_ha, created_by)
        VALUES (UPPER(TRIM(p_plot_code)), p_farmer_id, v_district_id, p_area_ha, p_user_id)
        RETURNING plot_id INTO p_plot_id;
        COMMIT;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20020, 'Plot code ' || UPPER(p_plot_code) || ' already exists.');
    END register_plot;

    PROCEDURE record_production(p_user_id IN NUMBER, p_farmer_id IN NUMBER, p_plot_id IN NUMBER,
                                p_crop_name IN VARCHAR2, p_year IN NUMBER, p_season IN VARCHAR2,
                                p_planting_date IN DATE, p_harvest_date IN DATE,
                                p_harvest_qty_kg IN NUMBER, p_fertilizer_kg IN NUMBER DEFAULT 0,
                                p_production_id OUT NUMBER) IS
        v_cnt       NUMBER;
        v_owner     plots.farmer_id%TYPE;
        v_crop_id   crops.crop_id%TYPE;
        v_season_id seasons.season_id%TYPE;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'RECORD_PRODUCTION');

        -- BR2: farmer, plot (owned by the farmer) and crop must exist
        SELECT COUNT(*) INTO v_cnt FROM farmers WHERE farmer_id = p_farmer_id;
        IF v_cnt = 0 THEN
            RAISE_APPLICATION_ERROR(-20010, 'BR2 violated: farmer id ' || p_farmer_id || ' does not exist.');
        END IF;
        BEGIN
            SELECT farmer_id INTO v_owner FROM plots WHERE plot_id = p_plot_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20011, 'BR2 violated: plot id ' || p_plot_id || ' does not exist.');
        END;
        IF v_owner <> p_farmer_id THEN
            RAISE_APPLICATION_ERROR(-20011, 'BR2 violated: plot ' || p_plot_id || ' belongs to farmer ' || v_owner ||
                                            ', not to farmer ' || p_farmer_id || '.');
        END IF;
        v_crop_id   := get_crop_id(p_crop_name);
        v_season_id := get_season_id(p_year, p_season);

        -- BR3: harvest quantity positive
        IF p_harvest_qty_kg IS NULL OR p_harvest_qty_kg <= 0 THEN
            RAISE_APPLICATION_ERROR(-20013, 'BR3 violated: harvest quantity must be greater than 0 kg.');
        END IF;
        IF NVL(p_fertilizer_kg, 0) < 0 THEN
            RAISE_APPLICATION_ERROR(-20013, 'Fertilizer quantity cannot be negative.');
        END IF;
        -- BR4: dates
        IF p_planting_date IS NULL OR p_harvest_date IS NULL THEN
            RAISE_APPLICATION_ERROR(-20014, 'BR4 violated: planting and harvest dates are required.');
        END IF;
        IF p_harvest_date < p_planting_date THEN
            RAISE_APPLICATION_ERROR(-20014, 'BR4 violated: harvest date ' || TO_CHAR(p_harvest_date, 'DD-Mon-YYYY') ||
                                            ' is before planting date ' || TO_CHAR(p_planting_date, 'DD-Mon-YYYY') || '.');
        END IF;
        IF p_harvest_date > SYSDATE THEN
            RAISE_APPLICATION_ERROR(-20014, 'BR4 violated: harvest date cannot be in the future.');
        END IF;

        INSERT INTO crop_production (plot_id, crop_id, season_id, planting_date, harvest_date,
                                     harvest_qty_kg, fertilizer_kg, created_by)
        VALUES (p_plot_id, v_crop_id, v_season_id, p_planting_date, p_harvest_date,
                p_harvest_qty_kg, NVL(p_fertilizer_kg, 0), p_user_id)
        RETURNING production_id INTO p_production_id;
        COMMIT;
    END record_production;

    PROCEDURE record_post_harvest(p_user_id IN NUMBER, p_production_id IN NUMBER, p_event_type IN VARCHAR2,
                                  p_quantity_kg IN NUMBER, p_event_date IN DATE,
                                  p_price_per_kg IN NUMBER DEFAULT NULL, p_loss_cause IN VARCHAR2 DEFAULT NULL,
                                  p_event_id OUT NUMBER) IS
        v_prod   crop_production%ROWTYPE;
        v_type   VARCHAR2(10) := UPPER(TRIM(p_event_type));
        v_sold   NUMBER;
        v_lost   NUMBER;
        v_stored NUMBER;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'RECORD_POST_HARVEST');

        IF v_type NOT IN ('SALE','STORAGE','LOSS') THEN
            RAISE_APPLICATION_ERROR(-20005, 'Event type must be SALE, STORAGE or LOSS (got "' || p_event_type || '").');
        END IF;
        IF p_quantity_kg IS NULL OR p_quantity_kg <= 0 THEN
            RAISE_APPLICATION_ERROR(-20013, 'BR3 violated: event quantity must be greater than 0 kg.');
        END IF;
        IF v_type = 'SALE' AND p_price_per_kg IS NULL THEN
            RAISE_APPLICATION_ERROR(-20005, 'A SALE needs a price per kg.');
        END IF;
        IF v_type = 'LOSS' AND TRIM(p_loss_cause) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20005, 'A LOSS needs a cause (e.g. pests, moisture, transport).');
        END IF;

        BEGIN
            SELECT * INTO v_prod FROM crop_production WHERE production_id = p_production_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20022, 'Production record ' || p_production_id || ' does not exist.');
        END;
        IF v_prod.production_status = 'REJECTED' THEN
            RAISE_APPLICATION_ERROR(-20019, 'BR8 violated: production ' || p_production_id || ' was REJECTED; no events allowed.');
        END IF;
        IF p_event_date < v_prod.harvest_date THEN
            RAISE_APPLICATION_ERROR(-20018, 'Event date ' || TO_CHAR(p_event_date, 'DD-Mon-YYYY') ||
                                            ' is before the harvest date ' || TO_CHAR(v_prod.harvest_date, 'DD-Mon-YYYY') || '.');
        END IF;

        SELECT NVL(SUM(CASE WHEN event_type = 'SALE'    THEN quantity_kg END), 0),
               NVL(SUM(CASE WHEN event_type = 'LOSS'    THEN quantity_kg END), 0),
               NVL(SUM(CASE WHEN event_type = 'STORAGE' THEN quantity_kg END), 0)
          INTO v_sold, v_lost, v_stored
          FROM post_harvest_events WHERE production_id = p_production_id;

        IF v_type = 'SALE'    THEN v_sold   := v_sold   + p_quantity_kg; END IF;
        IF v_type = 'LOSS'    THEN v_lost   := v_lost   + p_quantity_kg; END IF;
        IF v_type = 'STORAGE' THEN v_stored := v_stored + p_quantity_kg; END IF;

        IF v_lost > v_prod.harvest_qty_kg THEN
            RAISE_APPLICATION_ERROR(-20015, 'BR5 violated: total loss ' || v_lost || ' kg exceeds the harvest of ' ||
                                            v_prod.harvest_qty_kg || ' kg.');
        END IF;
        IF v_sold + v_lost > v_prod.harvest_qty_kg THEN
            RAISE_APPLICATION_ERROR(-20016, 'BR6 violated: sold (' || v_sold || ' kg) + lost (' || v_lost ||
                                            ' kg) exceeds the harvest of ' || v_prod.harvest_qty_kg || ' kg.');
        END IF;
        IF v_sold + v_lost + v_stored > v_prod.harvest_qty_kg THEN
            RAISE_APPLICATION_ERROR(-20017, 'Sold + lost + stored (' || (v_sold + v_lost + v_stored) ||
                                            ' kg) exceeds the harvest of ' || v_prod.harvest_qty_kg || ' kg.');
        END IF;

        INSERT INTO post_harvest_events (production_id, event_type, quantity_kg, price_per_kg,
                                         loss_cause, event_date, recorded_by)
        VALUES (p_production_id, v_type, p_quantity_kg,
                CASE WHEN v_type = 'SALE' THEN p_price_per_kg END,
                CASE WHEN v_type = 'LOSS' THEN TRIM(p_loss_cause) END,
                p_event_date, p_user_id)
        RETURNING event_id INTO p_event_id;
        COMMIT;
    END record_post_harvest;

    -- ---------------------------------------------------------- AGRI_OFFICER
    PROCEDURE verify_production(p_user_id IN NUMBER, p_production_id IN NUMBER, p_decision IN VARCHAR2) IS
        v_status crop_production.production_status%TYPE;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'VERIFY_PRODUCTION');

        IF UPPER(p_decision) NOT IN ('VERIFIED','REJECTED') THEN
            RAISE_APPLICATION_ERROR(-20019, 'Decision must be VERIFIED or REJECTED.');
        END IF;
        BEGIN
            SELECT production_status INTO v_status FROM crop_production
             WHERE production_id = p_production_id FOR UPDATE;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(-20022, 'Production record ' || p_production_id || ' does not exist.');
        END;
        IF v_status NOT IN ('PENDING','FLAGGED') THEN
            RAISE_APPLICATION_ERROR(-20019, 'BR8 violated: record ' || p_production_id || ' is already ' || v_status ||
                                            '; only PENDING or FLAGGED records can be decided.');
        END IF;

        UPDATE crop_production
           SET production_status = UPPER(p_decision), verified_by = p_user_id, verified_at = SYSDATE
         WHERE production_id = p_production_id;
        COMMIT;
    END verify_production;

    PROCEDURE review_alert(p_user_id IN NUMBER, p_alert_id IN NUMBER, p_new_status IN VARCHAR2, p_note IN VARCHAR2) IS
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'REVIEW_ALERT');
        IF UPPER(p_new_status) NOT IN ('REVIEWED','CLOSED') THEN
            RAISE_APPLICATION_ERROR(-20019, 'Alert status must be REVIEWED or CLOSED.');
        END IF;
        IF TRIM(p_note) IS NULL THEN
            RAISE_APPLICATION_ERROR(-20005, 'Please write a review note explaining the decision.');
        END IF;

        UPDATE alerts
           SET alert_status = UPPER(p_new_status), review_note = p_note, reviewed_by = p_user_id
         WHERE alert_id = p_alert_id;
        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20022, 'Alert ' || p_alert_id || ' does not exist.');
        END IF;
        COMMIT;
    END review_alert;

    -- ---------------------------------------------------------- ADMIN
    PROCEDURE add_crop(p_user_id IN NUMBER, p_crop_name IN VARCHAR2, p_category IN VARCHAR2,
                       p_max_yield_kg_ha IN NUMBER, p_crop_id OUT NUMBER) IS
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'MANAGE_REFERENCE');
        IF p_max_yield_kg_ha IS NULL OR p_max_yield_kg_ha <= 0 THEN
            RAISE_APPLICATION_ERROR(-20013, 'Maximum plausible yield must be greater than 0.');
        END IF;
        INSERT INTO crops (crop_name, crop_category, max_yield_kg_ha)
        VALUES (INITCAP(TRIM(p_crop_name)), p_category, p_max_yield_kg_ha)
        RETURNING crop_id INTO p_crop_id;
        INSERT INTO crop_aliases (alias_name, crop_id) VALUES (UPPER(TRIM(p_crop_name)), p_crop_id);
        agri_security_pkg.log_event(p_user_id, 'CROPS', p_crop_id, 'ADD_CROP', p_crop_name);
        COMMIT;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20020, 'Crop "' || p_crop_name || '" already exists.');
    END add_crop;

    PROCEDURE add_crop_alias(p_user_id IN NUMBER, p_alias IN VARCHAR2, p_crop_name IN VARCHAR2) IS
        v_crop_id crops.crop_id%TYPE;
    BEGIN
        agri_security_pkg.verify_access(p_user_id, 'MANAGE_REFERENCE');
        v_crop_id := get_crop_id(p_crop_name);
        INSERT INTO crop_aliases (alias_name, crop_id) VALUES (UPPER(TRIM(p_alias)), v_crop_id);
        agri_security_pkg.log_event(p_user_id, 'CROP_ALIASES', NULL, 'ADD_ALIAS', p_alias || ' -> ' || p_crop_name);
        COMMIT;
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            ROLLBACK;
            RAISE_APPLICATION_ERROR(-20020, 'Alias "' || p_alias || '" already exists.');
    END add_crop_alias;

END agri_ops_pkg;
/
SHOW ERRORS
PROMPT === 04_ops_pkg.sql completed ===

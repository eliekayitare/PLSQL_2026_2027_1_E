-- ============================================================================
-- PROJECT: Smart Medicine & Vaccine Tracking and Locator System (Kigali)
-- COURSE:  INSY 8311 - Database Development with PL/SQL
-- STUDENT: Senga Samuel Beni (24002) | Group E
-- FILE:    03_business_rules_pkg.sql
-- PURPOSE: Configurable rule constants, PL/SQL role & active-account security,
--          Haversine GPS distance function, all 13 business rules, explicit
--          cursor reports, and negative/positive test suite
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;

-- ============================================================================
-- PACKAGE 1: PKG_MEDTRACK_CONSTANTS
-- Isolates all business thresholds and custom error codes in one place
-- so any rule can be modified and recompiled cleanly during live defense.
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_medtrack_constants AS
    -- Configurable Business Rule Thresholds
    c_near_expiry_days          CONSTANT PLS_INTEGER := 30;
    c_max_reservation_qty       CONSTANT PLS_INTEGER := 20;
    c_default_search_radius_km  CONSTANT NUMBER      := 10.00;
    c_reservation_hold_hours    CONSTANT PLS_INTEGER := 24;
    c_default_vax_min_temp_c    CONSTANT NUMBER(5,2) := 2.00;
    c_default_vax_max_temp_c    CONSTANT NUMBER(5,2) := 8.00;
    c_earth_radius_km           CONSTANT NUMBER      := 6371.00;

    -- Custom Application Error Codes (-20001 to -20099)
    err_inactive_user           CONSTANT PLS_INTEGER := -20001;
    err_unauthorized_role       CONSTANT PLS_INTEGER := -20002;
    err_unverified_pharmacy     CONSTANT PLS_INTEGER := -20003;
    err_negative_quantity       CONSTANT PLS_INTEGER := -20004;
    err_expired_batch           CONSTANT PLS_INTEGER := -20005;
    err_insufficient_stock      CONSTANT PLS_INTEGER := -20006;
    err_prescription_required   CONSTANT PLS_INTEGER := -20007;
    err_cold_chain_breach       CONSTANT PLS_INTEGER := -20008;
    err_reservation_limit       CONSTANT PLS_INTEGER := -20009;
    err_duplicate_registration  CONSTANT PLS_INTEGER := -20010;
    err_not_found               CONSTANT PLS_INTEGER := -20011;
END pkg_medtrack_constants;
/

-- ============================================================================
-- PACKAGE 2: PKG_MEDTRACK_SECURITY
-- Enforces database-level role and active-account verification on every action.
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_medtrack_security AS
    PROCEDURE validate_user_access(
        p_user_id       IN  NUMBER,
        p_allowed_roles IN  VARCHAR2, -- Comma-separated role codes e.g. 'ADMIN,PHARMACY_STAFF'
        p_username      OUT VARCHAR2,
        p_role_code     OUT VARCHAR2
    );
END pkg_medtrack_security;
/

CREATE OR REPLACE PACKAGE BODY pkg_medtrack_security AS

    PROCEDURE validate_user_access(
        p_user_id       IN  NUMBER,
        p_allowed_roles IN  VARCHAR2,
        p_username      OUT VARCHAR2,
        p_role_code     OUT VARCHAR2
    ) IS
        v_is_active CHAR(1);
    BEGIN
        SELECT u.username, u.is_active, r.role_code
        INTO p_username, v_is_active, p_role_code
        FROM users u
        JOIN roles r ON u.role_id = r.role_id
        WHERE u.user_id = p_user_id;

        IF v_is_active <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_inactive_user,
                'ACCESS DENIED: User account [' || p_username || '] is INACTIVE and cannot perform any operation.'
            );
        END IF;

        IF INSTR(',' || UPPER(REPLACE(p_allowed_roles, ' ', '')) || ',', ',' || UPPER(p_role_code) || ',') = 0 THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_unauthorized_role,
                'ACCESS DENIED: User [' || p_username || '] with role [' || p_role_code ||
                '] is not authorized. Required role(s): [' || p_allowed_roles || '].'
            );
        END IF;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_not_found,
                'ACCESS DENIED: User ID [' || NVL(TO_CHAR(p_user_id), 'NULL') || '] does not exist.'
            );
    END validate_user_access;

END pkg_medtrack_security;
/

-- ============================================================================
-- PACKAGE 3: PKG_MEDTRACK_OPS
-- Core Business Operations: Haversine Locator, Pharmacy Verification,
-- Inventory & Vaccine Stock Management, Reservations, and Cursor Reports.
-- ============================================================================
CREATE OR REPLACE PACKAGE pkg_medtrack_ops AS

    -- Function: Haversine Great-Circle Distance in Kilometers
    FUNCTION calc_distance_km(
        p_lat1 IN NUMBER,
        p_lon1 IN NUMBER,
        p_lat2 IN NUMBER,
        p_lon2 IN NUMBER
    ) RETURN NUMBER DETERMINISTIC;

    -- Procedure 1: Register a new pharmacy (starts unverified per Rule 8)
    PROCEDURE register_pharmacy(
        p_actor_user_id     IN  NUMBER,
        p_owner_user_id     IN  NUMBER,
        p_sector_id         IN  NUMBER,
        p_reg_number        IN  VARCHAR2,
        p_pharmacy_name     IN  VARCHAR2,
        p_facility_type     IN  VARCHAR2,
        p_contact_phone     IN  VARCHAR2,
        p_latitude          IN  NUMBER,
        p_longitude         IN  NUMBER,
        p_vax_authorized    IN  CHAR DEFAULT 'N',
        p_new_pharmacy_id   OUT NUMBER
    );

    -- Procedure 2: Verify a licensed pharmacy (ADMIN only per Rule 8)
    PROCEDURE verify_pharmacy(
        p_admin_user_id     IN NUMBER,
        p_pharmacy_id       IN NUMBER
    );

    -- Procedure 3: Update medicine inventory (RECEIPT, DISPENSE, ADJUSTMENT)
    PROCEDURE update_medicine_stock(
        p_staff_user_id     IN NUMBER,
        p_pharmacy_id       IN NUMBER,
        p_medicine_id       IN NUMBER,
        p_batch_number      IN VARCHAR2,
        p_movement_type     IN VARCHAR2,
        p_quantity          IN NUMBER,
        p_unit_price_rwf    IN NUMBER,
        p_expiry_date       IN DATE,
        p_remarks           IN VARCHAR2 DEFAULT NULL
    );

    -- Procedure 4: Update vaccine inventory & cold-chain reading (AUTHORIZED_PROVIDER)
    PROCEDURE log_vaccine_temp_and_stock(
        p_provider_user_id  IN NUMBER,
        p_pharmacy_id       IN NUMBER,
        p_vaccine_id        IN NUMBER,
        p_batch_number      IN VARCHAR2,
        p_storage_unit      IN VARCHAR2,
        p_recorded_temp_c   IN NUMBER,
        p_vials_delta       IN NUMBER,
        p_expiry_date       IN DATE
    );

    -- Procedure 5: Patient nearest-pharmacy search & availability request logger
    PROCEDURE find_nearest_pharmacies(
        p_patient_user_id   IN  NUMBER,
        p_medicine_id       IN  NUMBER,
        p_requested_qty     IN  NUMBER,
        p_max_radius_km     IN  NUMBER DEFAULT pkg_medtrack_constants.c_default_search_radius_km,
        p_request_id        OUT NUMBER
    );

    -- Procedure 6: Reserve medicine batch at a verified pharmacy (Rules 4, 6, 7, 8, 13)
    PROCEDURE reserve_medicine(
        p_patient_user_id   IN  NUMBER,
        p_pharmacy_id       IN  NUMBER,
        p_inventory_id      IN  NUMBER,
        p_quantity          IN  NUMBER,
        p_prescription_code IN  VARCHAR2 DEFAULT NULL,
        p_request_id        IN  NUMBER   DEFAULT NULL,
        p_reservation_id    OUT NUMBER
    );

    -- Procedure 7: Complete reservation pickup & deduct physical stock
    PROCEDURE complete_reservation_pickup(
        p_staff_user_id     IN NUMBER,
        p_reservation_id    IN NUMBER
    );

    -- Procedure 8: Explicit Cursor Report of Available Medicines by District/Pharmacy
    PROCEDURE print_pharmacy_availability_report(
        p_district_name     IN VARCHAR2 DEFAULT NULL
    );

END pkg_medtrack_ops;
/

CREATE OR REPLACE PACKAGE BODY pkg_medtrack_ops AS

    -- ------------------------------------------------------------------------
    -- 1. Haversine GPS Distance Formula (km)
    -- ------------------------------------------------------------------------
    FUNCTION calc_distance_km(
        p_lat1 IN NUMBER,
        p_lon1 IN NUMBER,
        p_lat2 IN NUMBER,
        p_lon2 IN NUMBER
    ) RETURN NUMBER DETERMINISTIC IS
        c_pi        CONSTANT NUMBER := 3.141592653589793;
        v_dlat      NUMBER;
        v_dlon      NUMBER;
        v_lat1_rad  NUMBER;
        v_lat2_rad  NUMBER;
        v_a         NUMBER;
        v_c         NUMBER;
    BEGIN
        IF p_lat1 IS NULL OR p_lon1 IS NULL OR p_lat2 IS NULL OR p_lon2 IS NULL THEN
            RETURN NULL;
        END IF;

        v_dlat     := (p_lat2 - p_lat1) * c_pi / 180;
        v_dlon     := (p_lon2 - p_lon1) * c_pi / 180;
        v_lat1_rad := p_lat1 * c_pi / 180;
        v_lat2_rad := p_lat2 * c_pi / 180;

        v_a := POWER(SIN(v_dlat / 2), 2) +
               COS(v_lat1_rad) * COS(v_lat2_rad) * POWER(SIN(v_dlon / 2), 2);
        v_c := 2 * ATAN2(SQRT(v_a), SQRT(1 - v_a));

        RETURN ROUND(pkg_medtrack_constants.c_earth_radius_km * v_c, 2);
    END calc_distance_km;

    -- ------------------------------------------------------------------------
    -- 2. Register Pharmacy (Rule 1: Unique Reg No, Rule 8: Starts Unverified)
    -- ------------------------------------------------------------------------
    PROCEDURE register_pharmacy(
        p_actor_user_id     IN  NUMBER,
        p_owner_user_id     IN  NUMBER,
        p_sector_id         IN  NUMBER,
        p_reg_number        IN  VARCHAR2,
        p_pharmacy_name     IN  VARCHAR2,
        p_facility_type     IN  VARCHAR2,
        p_contact_phone     IN  VARCHAR2,
        p_latitude          IN  NUMBER,
        p_longitude         IN  NUMBER,
        p_vax_authorized    IN  CHAR DEFAULT 'N',
        p_new_pharmacy_id   OUT NUMBER
    ) IS
        v_username  VARCHAR2(50);
        v_role      VARCHAR2(30);
        v_dup_count NUMBER;
    BEGIN
        pkg_medtrack_security.validate_user_access(
            p_actor_user_id, 'ADMIN,PHARMACY_STAFF', v_username, v_role
        );

        SELECT COUNT(*) INTO v_dup_count
        FROM pharmacies
        WHERE UPPER(registration_number) = UPPER(TRIM(p_reg_number));

        IF v_dup_count > 0 THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_duplicate_registration,
                'RULE 1 VIOLATION: Registration number [' || p_reg_number || '] is already registered to another pharmacy.'
            );
        END IF;

        INSERT INTO pharmacies (
            owner_user_id, sector_id, registration_number, pharmacy_name,
            facility_type, contact_phone, latitude, longitude,
            is_verified, is_vaccine_authorized
        ) VALUES (
            p_owner_user_id, p_sector_id, UPPER(TRIM(p_reg_number)), TRIM(p_pharmacy_name),
            UPPER(TRIM(p_facility_type)), TRIM(p_contact_phone), p_latitude, p_longitude,
            'N', UPPER(NVL(p_vax_authorized, 'N'))
        ) RETURNING pharmacy_id INTO p_new_pharmacy_id;

        DBMS_OUTPUT.PUT_LINE('Pharmacy [' || p_pharmacy_name || '] registered with ID=' || p_new_pharmacy_id || ' (Status: PENDING VERIFICATION).');
    END register_pharmacy;

    -- ------------------------------------------------------------------------
    -- 3. Verify Pharmacy (ADMIN only - Rule 8)
    -- ------------------------------------------------------------------------
    PROCEDURE verify_pharmacy(
        p_admin_user_id IN NUMBER,
        p_pharmacy_id   IN NUMBER
    ) IS
        v_username VARCHAR2(50);
        v_role     VARCHAR2(30);
    BEGIN
        pkg_medtrack_security.validate_user_access(
            p_admin_user_id, 'ADMIN', v_username, v_role
        );

        UPDATE pharmacies
        SET is_verified = 'Y',
            verified_by = p_admin_user_id,
            verified_at = SYSTIMESTAMP,
            updated_at  = SYSTIMESTAMP
        WHERE pharmacy_id = p_pharmacy_id;

        IF SQL%ROWCOUNT = 0 THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_not_found,
                'Pharmacy ID [' || p_pharmacy_id || '] was not found.'
            );
        END IF;

        DBMS_OUTPUT.PUT_LINE('Pharmacy ID=' || p_pharmacy_id || ' verified by Admin [' || v_username || '].');
    END verify_pharmacy;

    -- ------------------------------------------------------------------------
    -- 4. Update Medicine Inventory (Rules 3, 4, 5, 8, 10)
    -- ------------------------------------------------------------------------
    PROCEDURE update_medicine_stock(
        p_staff_user_id     IN NUMBER,
        p_pharmacy_id       IN NUMBER,
        p_medicine_id       IN NUMBER,
        p_batch_number      IN VARCHAR2,
        p_movement_type     IN VARCHAR2,
        p_quantity          IN NUMBER,
        p_unit_price_rwf    IN NUMBER,
        p_expiry_date       IN DATE,
        p_remarks           IN VARCHAR2 DEFAULT NULL
    ) IS
        v_username      VARCHAR2(50);
        v_role          VARCHAR2(30);
        v_is_verified   CHAR(1);
        v_inv_id        NUMBER;
        v_curr_qty      NUMBER;
        v_res_qty       NUMBER;
        v_new_qty       NUMBER;
        v_mov_type      VARCHAR2(25) := UPPER(TRIM(p_movement_type));
    BEGIN
        pkg_medtrack_security.validate_user_access(
            p_staff_user_id, 'ADMIN,PHARMACY_STAFF', v_username, v_role
        );

        -- Rule 8: Pharmacy must be verified before participating
        BEGIN
            SELECT is_verified INTO v_is_verified
            FROM pharmacies WHERE pharmacy_id = p_pharmacy_id;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                RAISE_APPLICATION_ERROR(pkg_medtrack_constants.err_not_found, 'Pharmacy ID [' || p_pharmacy_id || '] not found.');
        END;

        IF v_is_verified <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_unverified_pharmacy,
                'RULE 8 VIOLATION: Pharmacy ID [' || p_pharmacy_id || '] is not verified by Rwanda FDA/Admin and cannot update stock.'
            );
        END IF;

        -- Rule 3: Quantity must be positive
        IF p_quantity IS NULL OR p_quantity <= 0 THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_negative_quantity,
                'RULE 3 VIOLATION: Stock movement quantity must be greater than 0 (received: ' || NVL(TO_CHAR(p_quantity), 'NULL') || ').'
            );
        END IF;

        -- Rule 4: Expired medicines cannot be received or dispensed as active stock
        IF p_expiry_date <= TRUNC(SYSDATE) AND v_mov_type <> 'EXPIRY_WRITEOFF' THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_expired_batch,
                'RULE 4 VIOLATION: Batch [' || p_batch_number || '] expired on ' || TO_CHAR(p_expiry_date, 'YYYY-MM-DD') || ' and cannot be stocked or dispensed.'
            );
        END IF;

        BEGIN
            SELECT inventory_id, quantity_available, reserved_quantity
            INTO v_inv_id, v_curr_qty, v_res_qty
            FROM inventory
            WHERE pharmacy_id = p_pharmacy_id
              AND medicine_id = p_medicine_id
              AND batch_number = TRIM(p_batch_number)
            FOR UPDATE;

            IF v_mov_type IN ('RECEIPT', 'ADJUSTMENT') THEN
                v_new_qty := v_curr_qty + p_quantity;
            ELSIF v_mov_type IN ('DISPENSE', 'EXPIRY_WRITEOFF') THEN
                IF (v_curr_qty - v_res_qty) < p_quantity AND v_mov_type = 'DISPENSE' THEN
                    RAISE_APPLICATION_ERROR(
                        pkg_medtrack_constants.err_insufficient_stock,
                        'RULE 3/6 VIOLATION: Unreserved stock (' || (v_curr_qty - v_res_qty) || ') is less than requested dispense (' || p_quantity || ').'
                    );
                ELSIF v_curr_qty < p_quantity THEN
                    RAISE_APPLICATION_ERROR(
                        pkg_medtrack_constants.err_negative_quantity,
                        'RULE 3 VIOLATION: Inventory quantity cannot become negative.'
                    );
                END IF;
                v_new_qty := v_curr_qty - p_quantity;
            ELSE
                RAISE_APPLICATION_ERROR(-20012, 'Invalid movement type [' || v_mov_type || '].');
            END IF;

            UPDATE inventory
            SET quantity_available = v_new_qty,
                unit_price_rwf     = NVL(p_unit_price_rwf, unit_price_rwf),
                expiry_date        = NVL(p_expiry_date, expiry_date),
                last_updated       = SYSTIMESTAMP,
                updated_by         = p_staff_user_id
            WHERE inventory_id = v_inv_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                IF v_mov_type <> 'RECEIPT' THEN
                    RAISE_APPLICATION_ERROR(
                        pkg_medtrack_constants.err_not_found,
                        'Batch [' || p_batch_number || '] does not exist in inventory for movement type [' || v_mov_type || '].'
                    );
                END IF;

                INSERT INTO inventory (
                    pharmacy_id, medicine_id, batch_number, quantity_available,
                    reserved_quantity, reorder_level, unit_price_rwf,
                    expiry_date, stock_status, last_updated, updated_by
                ) VALUES (
                    p_pharmacy_id, p_medicine_id, TRIM(p_batch_number), p_quantity,
                    0, 20, p_unit_price_rwf,
                    p_expiry_date, 'AVAILABLE', SYSTIMESTAMP, p_staff_user_id
                );
        END;

        DBMS_OUTPUT.PUT_LINE('Stock updated successfully by [' || v_username || '] for Batch [' || p_batch_number || '].');
    END update_medicine_stock;

    -- ------------------------------------------------------------------------
    -- 5. Log Vaccine Cold-Chain Temp & Stock (Rules 11 & 12)
    -- ------------------------------------------------------------------------
    PROCEDURE log_vaccine_temp_and_stock(
        p_provider_user_id  IN NUMBER,
        p_pharmacy_id       IN NUMBER,
        p_vaccine_id        IN NUMBER,
        p_batch_number      IN VARCHAR2,
        p_storage_unit      IN VARCHAR2,
        p_recorded_temp_c   IN NUMBER,
        p_vials_delta       IN NUMBER,
        p_expiry_date       IN DATE
    ) IS
        v_username      VARCHAR2(50);
        v_role          VARCHAR2(30);
        v_vax_auth      CHAR(1);
        v_min_temp      NUMBER(5,2);
        v_max_temp      NUMBER(5,2);
        v_cc_status     VARCHAR2(25);
        v_cc_notes      VARCHAR2(255);
        v_vax_inv_id    NUMBER;
        v_curr_vials    NUMBER;
    BEGIN
        pkg_medtrack_security.validate_user_access(
            p_provider_user_id, 'ADMIN,AUTHORIZED_PROVIDER', v_username, v_role
        );

        SELECT is_vaccine_authorized INTO v_vax_auth
        FROM pharmacies WHERE pharmacy_id = p_pharmacy_id;

        IF v_vax_auth <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_unverified_pharmacy,
                'RULE 8/11 VIOLATION: Facility ID [' || p_pharmacy_id || '] is not an authorized cold-chain vaccine provider.'
            );
        END IF;

        IF p_expiry_date <= TRUNC(SYSDATE) THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_expired_batch,
                'RULE 4/11 VIOLATION: Vaccine batch [' || p_batch_number || '] is expired (' || TO_CHAR(p_expiry_date, 'YYYY-MM-DD') || ').'
            );
        END IF;

        SELECT min_storage_temp_c, max_storage_temp_c
        INTO v_min_temp, v_max_temp
        FROM vaccines WHERE vaccine_id = p_vaccine_id;

        -- Rule 12: Check cold-chain temperature window
        IF p_recorded_temp_c < v_min_temp OR p_recorded_temp_c > v_max_temp THEN
            v_cc_status := 'EXCURSION_ALERT';
            v_cc_notes  := 'Cold-chain breach: recorded ' || p_recorded_temp_c || 'C outside [' || v_min_temp || 'C .. ' || v_max_temp || 'C]';
        ELSE
            v_cc_status := 'COMPLIANT';
            v_cc_notes  := NULL;
        END IF;

        BEGIN
            SELECT vax_inventory_id, vials_available
            INTO v_vax_inv_id, v_curr_vials
            FROM vaccine_inventory
            WHERE pharmacy_id = p_pharmacy_id
              AND vaccine_id = p_vaccine_id
              AND batch_number = TRIM(p_batch_number)
            FOR UPDATE;

            IF (v_curr_vials + p_vials_delta) < 0 THEN
                RAISE_APPLICATION_ERROR(
                    pkg_medtrack_constants.err_negative_quantity,
                    'RULE 3 VIOLATION: Vaccine vials available cannot be negative.'
                );
            END IF;

            UPDATE vaccine_inventory
            SET vials_available        = v_curr_vials + p_vials_delta,
                storage_unit_code      = p_storage_unit,
                current_temp_c         = p_recorded_temp_c,
                cold_chain_status      = v_cc_status,
                cold_chain_issue_notes = v_cc_notes,
                last_temp_check_at     = SYSTIMESTAMP,
                last_updated           = SYSTIMESTAMP,
                updated_by             = p_provider_user_id
            WHERE vax_inventory_id = v_vax_inv_id;

        EXCEPTION
            WHEN NO_DATA_FOUND THEN
                IF p_vials_delta < 0 THEN
                    RAISE_APPLICATION_ERROR(pkg_medtrack_constants.err_negative_quantity, 'Initial vaccine stock cannot be negative.');
                END IF;

                INSERT INTO vaccine_inventory (
                    pharmacy_id, vaccine_id, batch_number, vials_available, reserved_vials,
                    storage_unit_code, current_temp_c, cold_chain_status, cold_chain_issue_notes,
                    expiry_date, last_temp_check_at, last_updated, updated_by
                ) VALUES (
                    p_pharmacy_id, p_vaccine_id, TRIM(p_batch_number), p_vials_delta, 0,
                    p_storage_unit, p_recorded_temp_c, v_cc_status, v_cc_notes,
                    p_expiry_date, SYSTIMESTAMP, SYSTIMESTAMP, p_provider_user_id
                );
        END;

        IF v_cc_status = 'EXCURSION_ALERT' THEN
            DBMS_OUTPUT.PUT_LINE('WARNING [Rule 12]: Cold-chain temperature breach (' || p_recorded_temp_c || 'C) logged! Batch marked EXCURSION_ALERT and hidden from confirmed availability.');
        ELSE
            DBMS_OUTPUT.PUT_LINE('Vaccine batch [' || p_batch_number || '] logged at ' || p_recorded_temp_c || 'C (COMPLIANT).');
        END IF;
    END log_vaccine_temp_and_stock;

    -- ------------------------------------------------------------------------
    -- 6. Nearest Verified Pharmacy Search (Rules 4, 8, 9)
    -- ------------------------------------------------------------------------
    PROCEDURE find_nearest_pharmacies(
        p_patient_user_id   IN  NUMBER,
        p_medicine_id       IN  NUMBER,
        p_requested_qty     IN  NUMBER,
        p_max_radius_km     IN  NUMBER DEFAULT pkg_medtrack_constants.c_default_search_radius_km,
        p_request_id        OUT NUMBER
    ) IS
        v_username      VARCHAR2(50);
        v_role          VARCHAR2(30);
        v_patient_id    NUMBER;
        v_pat_lat       NUMBER(9,6);
        v_pat_lon       NUMBER(9,6);
        v_best_pharm_id NUMBER := NULL;
        v_best_dist_km  NUMBER := NULL;
        v_match_count   PLS_INTEGER := 0;
    BEGIN
        pkg_medtrack_security.validate_user_access(
            p_patient_user_id, 'PATIENT,ADMIN', v_username, v_role
        );

        SELECT patient_id, latitude, longitude
        INTO v_patient_id, v_pat_lat, v_pat_lon
        FROM patients WHERE user_id = p_patient_user_id;

        DBMS_OUTPUT.PUT_LINE('--- Nearest Verified Pharmacies in Kigali (Radius <= ' || p_max_radius_km || ' km) ---');

        FOR rec IN (
            SELECT
                p.pharmacy_id,
                p.pharmacy_name,
                d.district_name,
                s.sector_name,
                i.inventory_id,
                i.batch_number,
                (i.quantity_available - i.reserved_quantity) AS net_available,
                i.unit_price_rwf,
                i.expiry_date,
                calc_distance_km(v_pat_lat, v_pat_lon, p.latitude, p.longitude) AS distance_km
            FROM pharmacies p
            JOIN sectors s   ON p.sector_id = s.sector_id
            JOIN districts d ON s.district_id = d.district_id
            JOIN inventory i ON p.pharmacy_id = i.pharmacy_id
            WHERE p.is_verified = 'Y'                                          -- Rule 8
              AND i.medicine_id = p_medicine_id
              AND i.expiry_date > TRUNC(SYSDATE)                               -- Rule 4
              AND i.stock_status NOT IN ('EXPIRED', 'QUARANTINED')
              AND (i.quantity_available - i.reserved_quantity) >= p_requested_qty
              AND calc_distance_km(v_pat_lat, v_pat_lon, p.latitude, p.longitude) <= p_max_radius_km
            ORDER BY distance_km ASC, net_available DESC                       -- Rule 9
        ) LOOP
            v_match_count := v_match_count + 1;
            IF v_match_count = 1 THEN
                v_best_pharm_id := rec.pharmacy_id;
                v_best_dist_km  := rec.distance_km;
            END IF;

            DBMS_OUTPUT.PUT_LINE(
                v_match_count || '. ' || rec.pharmacy_name || ' (' || rec.sector_name || ', ' || rec.district_name || ')' ||
                ' | Dist: ' || rec.distance_km || ' km | Net Stock: ' || rec.net_available ||
                ' | Price: ' || rec.unit_price_rwf || ' RWF | InvID: ' || rec.inventory_id
            );
        END LOOP;

        INSERT INTO availability_requests (
            patient_id, item_category, medicine_id, requested_quantity,
            search_latitude, search_longitude, max_radius_km,
            matched_pharmacy_id, matched_distance_km, request_status,
            resolved_at
        ) VALUES (
            v_patient_id, 'MEDICINE', p_medicine_id, p_requested_qty,
            v_pat_lat, v_pat_lon, p_max_radius_km,
            v_best_pharm_id, v_best_dist_km,
            CASE WHEN v_match_count > 0 THEN 'MATCHED' ELSE 'NO_STOCK_FOUND' END,
            CASE WHEN v_match_count > 0 THEN SYSTIMESTAMP ELSE NULL END
        ) RETURNING request_id INTO p_request_id;

        IF v_match_count = 0 THEN
            DBMS_OUTPUT.PUT_LINE('No verified pharmacy within ' || p_max_radius_km || ' km has ' || p_requested_qty || ' non-expired units.');
        END IF;
    END find_nearest_pharmacies;

    -- ------------------------------------------------------------------------
    -- 7. Reserve Medicine Batch (Rules 4, 6, 7, 8, 13)
    -- ------------------------------------------------------------------------
    PROCEDURE reserve_medicine(
        p_patient_user_id   IN  NUMBER,
        p_pharmacy_id       IN  NUMBER,
        p_inventory_id      IN  NUMBER,
        p_quantity          IN  NUMBER,
        p_prescription_code IN  VARCHAR2 DEFAULT NULL,
        p_request_id        IN  NUMBER   DEFAULT NULL,
        p_reservation_id    OUT NUMBER
    ) IS
        v_username      VARCHAR2(50);
        v_role          VARCHAR2(30);
        v_patient_id    NUMBER;
        v_is_verified   CHAR(1);
        v_qty_avail     NUMBER;
        v_qty_res       NUMBER;
        v_expiry_date   DATE;
        v_stock_status  VARCHAR2(20);
        v_req_rx        CHAR(1);
        v_med_name      VARCHAR2(150);
    BEGIN
        pkg_medtrack_security.validate_user_access(
            p_patient_user_id, 'PATIENT,ADMIN', v_username, v_role
        );

        SELECT patient_id INTO v_patient_id
        FROM patients WHERE user_id = p_patient_user_id;

        IF p_quantity IS NULL OR p_quantity <= 0 THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_negative_quantity,
                'RULE 3 VIOLATION: Reservation quantity must be greater than zero.'
            );
        END IF;

        IF p_quantity > pkg_medtrack_constants.c_max_reservation_qty THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_reservation_limit,
                'RESERVATION CAP EXCEEDED: Maximum units per reservation is ' || pkg_medtrack_constants.c_max_reservation_qty || '.'
            );
        END IF;

        -- Lock inventory row & join pharmacy + medicine details
        SELECT p.is_verified, i.quantity_available, i.reserved_quantity,
               i.expiry_date, i.stock_status, m.requires_prescription, m.brand_name
        INTO v_is_verified, v_qty_avail, v_qty_res,
             v_expiry_date, v_stock_status, v_req_rx, v_med_name
        FROM inventory i
        JOIN pharmacies p ON i.pharmacy_id = p.pharmacy_id
        JOIN medicines m  ON i.medicine_id = m.medicine_id
        WHERE i.inventory_id = p_inventory_id
          AND i.pharmacy_id  = p_pharmacy_id
        FOR UPDATE OF i.quantity_available;

        -- Rule 8: Pharmacy must be verified
        IF v_is_verified <> 'Y' THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_unverified_pharmacy,
                'RULE 8 VIOLATION: Cannot reserve from an unverified pharmacy.'
            );
        END IF;

        -- Rule 4: Expired medicines cannot be reserved
        IF v_expiry_date <= TRUNC(SYSDATE) OR v_stock_status IN ('EXPIRED', 'QUARANTINED') THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_expired_batch,
                'RULE 4 VIOLATION: Selected batch of [' || v_med_name || '] is expired or quarantined.'
            );
        END IF;

        -- Rule 6: Reservations cannot exceed unreserved available stock
        IF (v_qty_avail - v_qty_res) < p_quantity THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_insufficient_stock,
                'RULE 6 VIOLATION: Requested quantity (' || p_quantity || ') exceeds net available stock (' || (v_qty_avail - v_qty_res) || ').'
            );
        END IF;

        -- Rule 13: Prescription-only medicines require a valid prescription code
        IF v_req_rx = 'Y' AND (p_prescription_code IS NULL OR LENGTH(TRIM(p_prescription_code)) < 5) THEN
            RAISE_APPLICATION_ERROR(
                pkg_medtrack_constants.err_prescription_required,
                'RULE 13 VIOLATION: [' || v_med_name || '] is a prescription-only medicine. A valid prescription code is required.'
            );
        END IF;

        INSERT INTO reservations (
            request_id, patient_id, pharmacy_id, inventory_id, reserved_quantity,
            prescription_code, prescription_verified,
            reservation_status, pickup_deadline
        ) VALUES (
            p_request_id, v_patient_id, p_pharmacy_id, p_inventory_id, p_quantity,
            TRIM(p_prescription_code),
            CASE WHEN v_req_rx = 'Y' THEN 'Y' ELSE 'N' END,
            'CONFIRMED',
            SYSTIMESTAMP + NUMTODSINTERVAL(pkg_medtrack_constants.c_reservation_hold_hours, 'HOUR')
        ) RETURNING reservation_id INTO p_reservation_id;

        -- Rule 7: Successful reservation updates reserved quantity immediately
        UPDATE inventory
        SET reserved_quantity = reserved_quantity + p_quantity,
            last_updated      = SYSTIMESTAMP,
            updated_by        = p_patient_user_id
        WHERE inventory_id = p_inventory_id;

        IF p_request_id IS NOT NULL THEN
            UPDATE availability_requests
            SET request_status = 'RESERVED',
                matched_pharmacy_id = p_pharmacy_id,
                resolved_at = SYSTIMESTAMP
            WHERE request_id = p_request_id;
        END IF;

        DBMS_OUTPUT.PUT_LINE('Reservation #' || p_reservation_id || ' CONFIRMED for ' || p_quantity || ' unit(s) of [' || v_med_name || '].');
    END reserve_medicine;

    -- ------------------------------------------------------------------------
    -- 8. Complete Reservation Pickup (Dispense physical stock & release hold)
    -- ------------------------------------------------------------------------
    PROCEDURE complete_reservation_pickup(
        p_staff_user_id     IN NUMBER,
        p_reservation_id    IN NUMBER
    ) IS
        v_username      VARCHAR2(50);
        v_role          VARCHAR2(30);
        v_inv_id        NUMBER;
        v_qty           NUMBER;
        v_status        VARCHAR2(20);
    BEGIN
        pkg_medtrack_security.validate_user_access(
            p_staff_user_id, 'ADMIN,PHARMACY_STAFF', v_username, v_role
        );

        SELECT inventory_id, reserved_quantity, reservation_status
        INTO v_inv_id, v_qty, v_status
        FROM reservations
        WHERE reservation_id = p_reservation_id
        FOR UPDATE;

        IF v_status <> 'CONFIRMED' THEN
            RAISE_APPLICATION_ERROR(-20013, 'Reservation #' || p_reservation_id || ' cannot be picked up from status [' || v_status || '].');
        END IF;

        UPDATE inventory
        SET quantity_available = quantity_available - v_qty,
            reserved_quantity  = reserved_quantity - v_qty,
            last_updated       = SYSTIMESTAMP,
            updated_by         = p_staff_user_id
        WHERE inventory_id = v_inv_id;

        UPDATE reservations
        SET reservation_status   = 'PICKED_UP',
            verified_by_staff_id = p_staff_user_id,
            updated_at           = SYSTIMESTAMP
        WHERE reservation_id = p_reservation_id;

        DBMS_OUTPUT.PUT_LINE('Reservation #' || p_reservation_id || ' completed and dispensed by [' || v_username || '].');
    END complete_reservation_pickup;

    -- ------------------------------------------------------------------------
    -- 9. Explicit Cursor Report: Pharmacy Availability Report
    -- ------------------------------------------------------------------------
    PROCEDURE print_pharmacy_availability_report(
        p_district_name IN VARCHAR2 DEFAULT NULL
    ) IS
        CURSOR c_avail_report (cp_district VARCHAR2) IS
            SELECT
                d.district_name,
                p.pharmacy_name,
                COUNT(DISTINCT i.medicine_id) AS distinct_medicines,
                SUM(i.quantity_available - i.reserved_quantity) AS total_net_units,
                SUM(CASE WHEN i.expiry_date <= TRUNC(SYSDATE) + pkg_medtrack_constants.c_near_expiry_days THEN 1 ELSE 0 END) AS near_expiry_batches
            FROM pharmacies p
            JOIN sectors s   ON p.sector_id = s.sector_id
            JOIN districts d ON s.district_id = d.district_id
            LEFT JOIN inventory i
                ON p.pharmacy_id = i.pharmacy_id
               AND i.expiry_date > TRUNC(SYSDATE)
               AND i.stock_status NOT IN ('EXPIRED', 'QUARANTINED')
            WHERE p.is_verified = 'Y'
              AND (cp_district IS NULL OR UPPER(d.district_name) = UPPER(TRIM(cp_district)))
            GROUP BY d.district_name, p.pharmacy_name
            ORDER BY d.district_name, total_net_units DESC NULLS LAST;

        v_rec c_avail_report%ROWTYPE;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('================================================================================');
        DBMS_OUTPUT.PUT_LINE('KIGALI PHARMACY AVAILABILITY REPORT (Filter: ' || NVL(p_district_name, 'ALL DISTRICTS') || ')');
        DBMS_OUTPUT.PUT_LINE('================================================================================');

        OPEN c_avail_report(p_district_name);
        LOOP
            FETCH c_avail_report INTO v_rec;
            EXIT WHEN c_avail_report%NOTFOUND;
            DBMS_OUTPUT.PUT_LINE(
                RPAD(v_rec.district_name, 12) || ' | ' ||
                RPAD(v_rec.pharmacy_name, 34) || ' | Meds: ' ||
                LPAD(v_rec.distinct_medicines, 3) || ' | Net Units: ' ||
                LPAD(NVL(v_rec.total_net_units, 0), 6) || ' | Near-Expiry: ' ||
                v_rec.near_expiry_batches
            );
        END LOOP;
        CLOSE c_avail_report;
    END print_pharmacy_availability_report;

END pkg_medtrack_ops;
/
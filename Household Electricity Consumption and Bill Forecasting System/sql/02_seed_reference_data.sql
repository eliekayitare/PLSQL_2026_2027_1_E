-- =============================================================================
-- INSY 8311: Database Development with PL/SQL (2026-2027/1)
-- Student  : MUHIRE Daddy (ID: 29637)
-- File     : 02_seed_reference_data.sql
-- Purpose  : Seeds initial system users (3 roles + inactive test account) and
--            progressive Rwanda-aligned 3-tier tariff structures.
-- =============================================================================

-- Seed System Users (Consumers, Utility Billing Officer, System Admin, + Suspended test user)
INSERT INTO USERS (username, full_name, email, role_name, account_status)
VALUES ('daddy_admin', 'MUHIRE Daddy (Admin)', '29637.admin@auca.ac.rw', 'ADMIN', 'ACTIVE');

INSERT INTO USERS (username, full_name, email, role_name, account_status)
VALUES ('reg_officer1', 'Uwimana Jean (Billing Officer)', 'uwimana.officer@reg.rw', 'BILLING_OFFICER', 'ACTIVE');

INSERT INTO USERS (username, full_name, email, role_name, account_status)
VALUES ('citizen_10001', 'Kamanzi Eric (Household Consumer)', 'kamanzi.10001@gmail.com', 'CONSUMER', 'ACTIVE');

INSERT INTO USERS (username, full_name, email, role_name, account_status)
VALUES ('citizen_10108', 'Mukamana Alice (EV Household)', 'alice.10108@gmail.com', 'CONSUMER', 'ACTIVE');

INSERT INTO USERS (username, full_name, email, role_name, account_status)
VALUES ('suspended_user', 'Niyonsaba Paul (Suspended)', 'paul.suspended@gmail.com', 'CONSUMER', 'SUSPENDED');

INSERT INTO USERS (username, full_name, email, role_name, account_status)
VALUES ('inactive_officer', 'Habimana Claude (Inactive)', 'claude.inactive@reg.rw', 'BILLING_OFFICER', 'INACTIVE');

-- Seed Progressive 3-Tier Tariffs across all 4 tariff schemes
-- Tier 1: 0-15 kWh, Tier 2: 15-50 kWh, Tier 3: >50 kWh (RWF/kWh inspired by REG CashPower brackets)
DECLARE
    v_admin_id NUMBER;
    PROCEDURE add_scheme_tiers(
        p_scheme VARCHAR2, p_r1 NUMBER, p_r2 NUMBER, p_r3 NUMBER
    ) IS
    BEGIN
        INSERT INTO TARIFF_TIERS (tariff_scheme, tier_number, tier_name, min_kwh, max_kwh, rate_per_kwh_rwf, updated_by_user_id)
        VALUES (p_scheme, 1, 'Lifeline Bracket (0-15 kWh)', 0, 15, p_r1, v_admin_id);
        INSERT INTO TARIFF_TIERS (tariff_scheme, tier_number, tier_name, min_kwh, max_kwh, rate_per_kwh_rwf, updated_by_user_id)
        VALUES (p_scheme, 2, 'Standard Bracket (15-50 kWh)', 15, 50, p_r2, v_admin_id);
        INSERT INTO TARIFF_TIERS (tariff_scheme, tier_number, tier_name, min_kwh, max_kwh, rate_per_kwh_rwf, updated_by_user_id)
        VALUES (p_scheme, 3, 'High-Demand Bracket (>50 kWh)', 50, NULL, p_r3, v_admin_id);
    END;
BEGIN
    SELECT user_id INTO v_admin_id FROM USERS WHERE username = 'daddy_admin';

    add_scheme_tiers('Flat',            89,  212, 249);
    add_scheme_tiers('Time_of_Use',     89,  220, 265);
    add_scheme_tiers('Peak_Valley',     85,  215, 275);
    add_scheme_tiers('Dynamic_Pricing', 95,  230, 290);

    COMMIT;
END;
/

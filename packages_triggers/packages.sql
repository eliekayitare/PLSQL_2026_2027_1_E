-- ======================================================================
-- File:   packages.sql
-- Course: INSY 8311 - Database Development with PL/SQL
-- Final Projects
-- Author: BYIRINGIRO FRED | ID: 20251IMA024
-- ============================================================================


//this package handle to update user password if is registering 
CREATE OR REPLACE PACKAGE pkg_users AS
    PROCEDURE add_user (
        p_user_id   IN NUMBER,
        p_role_id   IN NUMBER,
        p_full_name IN VARCHAR2,
        p_username  IN VARCHAR2,
        p_email     IN VARCHAR2,
        p_phone     IN VARCHAR2,
        p_password  IN VARCHAR2
    );
    PROCEDURE update_password (
        p_user_id  IN NUMBER,
        p_new_pass IN VARCHAR2
    );
END pkg_users;
/

CREATE OR REPLACE PACKAGE BODY pkg_users AS

    PROCEDURE add_user (
        p_user_id   IN NUMBER,
        p_role_id   IN NUMBER,
        p_full_name IN VARCHAR2,
        p_username  IN VARCHAR2,
        p_email     IN VARCHAR2,
        p_phone     IN VARCHAR2,
        p_password  IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO users (user_id, role_id, full_name, username, email, phone, password_hash, created_at)
        VALUES (p_user_id, p_role_id, p_full_name, p_username, p_email, p_phone, p_password, SYSTIMESTAMP);
        COMMIT;
    END add_user;

    PROCEDURE update_password (
        p_user_id  IN NUMBER,
        p_new_pass IN VARCHAR2
    ) IS
    BEGIN
        UPDATE users
        SET password_hash = p_new_pass
        WHERE user_id = p_user_id;
        COMMIT;
    END update_password;

END pkg_users;
/

//this approve or reject listins records
CREATE OR REPLACE PACKAGE pkg_listings AS
    PROCEDURE approve_listing (
        p_listing_id  IN NUMBER,
        p_verifier_id IN NUMBER
    );
    PROCEDURE reject_listing (
        p_listing_id  IN NUMBER,
        p_verifier_id IN NUMBER
    );
END pkg_listings;
/

CREATE OR REPLACE PACKAGE BODY pkg_listings AS

    PROCEDURE approve_listing (
        p_listing_id  IN NUMBER,
        p_verifier_id IN NUMBER
    ) IS
    BEGIN
        UPDATE listings
        SET listing_status = 'APPROVED',
            approved_by    = p_verifier_id
        WHERE listing_id = p_listing_id;
        COMMIT;
    END approve_listing;

    PROCEDURE reject_listing (
        p_listing_id  IN NUMBER,
        p_verifier_id IN NUMBER
    ) IS
    BEGIN
        UPDATE listings
        SET listing_status = 'REJECTED',
            approved_by    = p_verifier_id
        WHERE listing_id = p_listing_id;
        COMMIT;
    END reject_listing;

END pkg_listings;
/

//this allows selle and admin to record sale and payments
CREATE OR REPLACE PACKAGE pkg_sales AS
    PROCEDURE new_sale (
        p_listing_id IN NUMBER,
        p_buyer_id   IN NUMBER,
        p_seller_id  IN NUMBER,
        p_price      IN NUMBER
    );
    PROCEDURE new_payment (
        p_sale_id   IN NUMBER,
        p_amount    IN NUMBER,
        p_method    IN VARCHAR2,
        p_reference IN VARCHAR2
    );
END pkg_sales;
/

CREATE OR REPLACE PACKAGE BODY pkg_sales AS

    PROCEDURE new_sale (
        p_listing_id IN NUMBER,
        p_buyer_id   IN NUMBER,
        p_seller_id  IN NUMBER,
        p_price      IN NUMBER
    ) IS
    BEGIN
        INSERT INTO sales (listing_id, buyer_id, seller_id, sale_price, sale_date, sale_status)
        VALUES (p_listing_id, p_buyer_id, p_seller_id, p_price, SYSTIMESTAMP, 'PENDING');
        COMMIT;
    END new_sale;

    PROCEDURE new_payment (
        p_sale_id   IN NUMBER,
        p_amount    IN NUMBER,
        p_method    IN VARCHAR2,
        p_reference IN VARCHAR2
    ) IS
    BEGIN
        INSERT INTO payments (sale_id, amount, payment_date, payment_method, payment_reference, payment_status)
        VALUES (p_sale_id, p_amount, SYSTIMESTAMP, p_method, p_reference, 'PAID');
        COMMIT;
    END new_payment;

END pkg_sales;
/

//this package approves listins status by spacify row and #1.2.3
CREATE OR REPLACE PACKAGE pkg_moto AS
    PROCEDURE approve_listing (
        p_listing_id  IN NUMBER,
        p_verifier_id IN NUMBER
    );
    FUNCTION count_completed_sales RETURN NUMBER;
END pkg_moto;
/

CREATE OR REPLACE PACKAGE BODY pkg_moto AS

    PROCEDURE approve_listing (
        p_listing_id  IN NUMBER,
        p_verifier_id IN NUMBER
    ) IS
    BEGIN
        UPDATE listings
        SET listing_status = 'APPROVED',
            approved_by    = p_verifier_id
        WHERE listing_id = p_listing_id;

    END approve_listing;

    FUNCTION count_completed_sales RETURN NUMBER IS
        v_total NUMBER := 0;
    BEGIN
        SELECT COUNT(*) INTO v_total
        FROM sales
        WHERE sale_status = 'COMPLETED';

        RETURN v_total;
    END count_completed_sales;

END pkg_moto;
/


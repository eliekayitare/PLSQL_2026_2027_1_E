
-- Reports, showing the 4 kinds of cursor:
--   print_top_crops    explicit cursor WITH a parameter
--                      (OPEN, FETCH, CLOSE by hand)
--   print_provinces    cursor FOR loop (Oracle opens/closes)
--   district_report    REF CURSOR: rows handed to the website
--   records_list, open_alerts, users_list: REF CURSORs too


CREATE OR REPLACE PACKAGE pkg_reports AS
    PROCEDURE print_top_crops(p_scope IN VARCHAR2 DEFAULT 'All crops');
    PROCEDURE print_provinces;

    PROCEDURE district_report(p_user_id IN  NUMBER,
                              p_scope   IN  VARCHAR2,
                              p_rows    OUT SYS_REFCURSOR);
    -- Farmers: their own records. Officers/admins: all app records.
    PROCEDURE records_list(p_user_id IN NUMBER, p_rows OUT SYS_REFCURSOR);
    PROCEDURE open_alerts(p_user_id IN NUMBER, p_rows OUT SYS_REFCURSOR);
    PROCEDURE users_list(p_user_id IN NUMBER, p_rows OUT SYS_REFCURSOR);
    -- Advice notes. Farmers: notes on their own records only.
    -- Give a record id to see only that record's notes.
    PROCEDURE notes_list(p_user_id   IN  NUMBER,
                         p_rows      OUT SYS_REFCURSOR,
                         p_record_id IN  NUMBER DEFAULT NULL);
    -- Survey records, filtered by crop and/or district (empty = all).
    -- The 200 biggest losses first.
    PROCEDURE survey_records(p_user_id     IN  NUMBER,
                             p_crop_id     IN  NUMBER,
                             p_district_id IN  NUMBER,
                             p_rows        OUT SYS_REFCURSOR);
END pkg_reports;
/

CREATE OR REPLACE PACKAGE BODY pkg_reports AS

    PROCEDURE print_top_crops(p_scope IN VARCHAR2 DEFAULT 'All crops') IS
        -- An explicit cursor with a parameter
        CURSOR c_top(p_which IN VARCHAR2) IS
            SELECT crop_name, loss_kg, share_pct
            FROM   v_q2_crop
            WHERE  scope = p_which
            ORDER  BY loss_kg DESC
            FETCH FIRST 5 ROWS ONLY;
        v_row  c_top%ROWTYPE;
        v_rank PLS_INTEGER := 0;
    BEGIN
        DBMS_OUTPUT.PUT_LINE('Top 5 crops by loss (' || p_scope || ')');
        OPEN c_top(p_scope);
        LOOP
            FETCH c_top INTO v_row;
            EXIT WHEN c_top%NOTFOUND;            -- no more rows
            v_rank := v_rank + 1;
            DBMS_OUTPUT.PUT_LINE(v_rank || '. ' || RPAD(v_row.crop_name, 20)
                || v_row.loss_kg || ' kg (' || v_row.share_pct || '%)');
        END LOOP;
        CLOSE c_top;
    END print_top_crops;

    PROCEDURE print_provinces IS
    BEGIN
        -- A cursor FOR loop: open, fetch and close are automatic
        FOR r IN (SELECT province_name, loss_kg, loss_pct_of_harvest
                  FROM   v_q3_province
                  WHERE  scope = 'Without paddy rice'
                  ORDER  BY loss_kg DESC) LOOP
            DBMS_OUTPUT.PUT_LINE(RPAD(r.province_name, 10) || r.loss_kg
                || ' kg lost (' || r.loss_pct_of_harvest || '% of harvest)');
        END LOOP;
    END print_provinces;

    PROCEDURE district_report(p_user_id IN  NUMBER,
                              p_scope   IN  VARCHAR2,
                              p_rows    OUT SYS_REFCURSOR) IS
    BEGIN
        pkg_rules.check_access(p_user_id, 'RUN_REPORTS');
        OPEN p_rows FOR
            SELECT district_name, province_name, records_with_loss,
                   loss_kg, share_pct, loss_pct_of_harvest
            FROM   v_q3_district
            WHERE  scope = p_scope
            ORDER  BY loss_kg DESC;
    END district_report;

    PROCEDURE records_list(p_user_id IN NUMBER, p_rows OUT SYS_REFCURSOR) IS
        v_role VARCHAR2(20) := pkg_rules.role_of(p_user_id);
    BEGIN
        IF v_role = 'FARMER' THEN
            pkg_rules.check_access(p_user_id, 'VIEW_OWN');
        ELSE
            pkg_rules.check_access(p_user_id, 'VIEW_ALL');
        END IF;

        OPEN p_rows FOR
            SELECT h.record_id, u.username AS farmer, d.district_name,
                   c.crop_name, h.plot_no, h.plot_area_sqm,
                   h.crop_harvest_kg AS harvest_kg,
                   l.total_loss_kg   AS reported_loss_kg,
                   p.predicted_loss_kg AS estimated_loss_kg,
                   h.created_at
            FROM   harvest_records h
            JOIN   app_users u ON u.user_id     = h.entered_by
            JOIN   districts d ON d.district_id = h.district_id
            JOIN   crops c     ON c.crop_id     = h.crop_id
            LEFT   JOIN loss_records l     ON l.record_id = h.record_id
            LEFT   JOIN loss_predictions p ON p.record_id = h.record_id
            WHERE  v_role <> 'FARMER' OR h.entered_by = p_user_id
            ORDER  BY h.record_id DESC;
    END records_list;

    PROCEDURE open_alerts(p_user_id IN NUMBER, p_rows OUT SYS_REFCURSOR) IS
    BEGIN
        pkg_rules.check_access(p_user_id, 'CLOSE_ALERT');
        OPEN p_rows FOR
            SELECT a.alert_id, a.record_id, u.username AS farmer,
                   c.crop_name, d.district_name, a.loss_pct, a.message,
                   a.created_at
            FROM   loss_alerts a
            JOIN   harvest_records h ON h.record_id   = a.record_id
            JOIN   app_users u       ON u.user_id     = h.entered_by
            JOIN   crops c           ON c.crop_id     = h.crop_id
            JOIN   districts d       ON d.district_id = h.district_id
            WHERE  a.status = 'OPEN'
            ORDER  BY a.alert_id;
    END open_alerts;

    PROCEDURE users_list(p_user_id IN NUMBER, p_rows OUT SYS_REFCURSOR) IS
    BEGIN
        pkg_rules.check_access(p_user_id, 'MANAGE_USERS');
        OPEN p_rows FOR                         -- no password hashes
            SELECT u.user_id, u.username, r.role_name, u.status, u.created_at
            FROM   app_users u JOIN roles r ON r.role_id = u.role_id
            ORDER  BY u.user_id;
    END users_list;

    PROCEDURE notes_list(p_user_id   IN  NUMBER,
                         p_rows      OUT SYS_REFCURSOR,
                         p_record_id IN  NUMBER DEFAULT NULL) IS
        v_role VARCHAR2(20) := pkg_rules.role_of(p_user_id);
    BEGIN
        IF v_role = 'FARMER' THEN
            pkg_rules.check_access(p_user_id, 'VIEW_OWN');
        ELSE
            pkg_rules.check_access(p_user_id, 'VIEW_ALL');
        END IF;

        OPEN p_rows FOR
            SELECT n.note_id, n.record_id, c.crop_name, d.district_name,
                   u.username AS officer, n.note_text, n.created_at
            FROM   advisory_notes n
            JOIN   harvest_records h ON h.record_id   = n.record_id
            JOIN   crops c           ON c.crop_id     = h.crop_id
            JOIN   districts d       ON d.district_id = h.district_id
            JOIN   app_users u       ON u.user_id     = n.officer_id
            WHERE  (v_role <> 'FARMER' OR h.entered_by = p_user_id)
            AND    (p_record_id IS NULL OR n.record_id = p_record_id)
            ORDER  BY n.note_id DESC;
    END notes_list;

    PROCEDURE survey_records(p_user_id     IN  NUMBER,
                             p_crop_id     IN  NUMBER,
                             p_district_id IN  NUMBER,
                             p_rows        OUT SYS_REFCURSOR) IS
    BEGIN
        pkg_rules.check_access(p_user_id, 'VIEW_ALL');
        OPEN p_rows FOR
            SELECT h.record_id, h.source_row_id, d.district_name, c.crop_name,
                   h.plot_area_sqm, h.crop_harvest_kg AS harvest_kg,
                   l.total_loss_kg AS loss_kg
            FROM   harvest_records h
            JOIN   districts d ON d.district_id = h.district_id
            JOIN   crops c     ON c.crop_id     = h.crop_id
            LEFT   JOIN loss_records l ON l.record_id = h.record_id
            WHERE  h.entered_by IS NULL                       -- survey rows
            AND    (p_crop_id     IS NULL OR h.crop_id     = p_crop_id)
            AND    (p_district_id IS NULL OR h.district_id = p_district_id)
            ORDER  BY l.total_loss_kg DESC NULLS LAST, h.record_id
            FETCH  FIRST 200 ROWS ONLY;
    END survey_records;

END pkg_reports;
/

-- Try the printed reports
SET SERVEROUTPUT ON
EXEC pkg_reports.print_top_crops('All crops')
EXEC pkg_reports.print_top_crops('Without paddy rice')
EXEC pkg_reports.print_provinces

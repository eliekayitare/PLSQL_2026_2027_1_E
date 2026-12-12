
CREATE OR REPLACE TRIGGER TRG_REPORT_DUPLICATE_CHECK
FOR INSERT OR UPDATE OF ITEM_ID, USER_ID, REPORT_TYPE,
                        INCIDENT_DATE, REPORT_STATUS
ON REPORTS
COMPOUND TRIGGER

    TYPE t_report_check IS RECORD (
        report_id      REPORTS.REPORT_ID%TYPE,
        item_id        REPORTS.ITEM_ID%TYPE,
        user_id        REPORTS.USER_ID%TYPE,
        report_type    REPORTS.REPORT_TYPE%TYPE,
        incident_date  REPORTS.INCIDENT_DATE%TYPE,
        report_status  REPORTS.REPORT_STATUS%TYPE
    );

    TYPE t_report_checks IS TABLE OF t_report_check
        INDEX BY PLS_INTEGER;

    g_reports t_report_checks;
    g_count   PLS_INTEGER := 0;

    AFTER EACH ROW IS
    BEGIN
        g_count := g_count + 1;

        g_reports(g_count).report_id     := :NEW.REPORT_ID;
        g_reports(g_count).item_id       := :NEW.ITEM_ID;
        g_reports(g_count).user_id       := :NEW.USER_ID;
        g_reports(g_count).report_type   := :NEW.REPORT_TYPE;
        g_reports(g_count).incident_date := :NEW.INCIDENT_DATE;
        g_reports(g_count).report_status := :NEW.REPORT_STATUS;
    END AFTER EACH ROW;

    AFTER STATEMENT IS
        v_duplicates NUMBER;
    BEGIN
        FOR i IN 1 .. g_count LOOP
            IF g_reports(i).report_status IN
                ('OPEN', 'MATCHED', 'CLAIM_PENDING')
            THEN
                SELECT COUNT(*)
                INTO v_duplicates
                FROM REPORTS r
                WHERE r.ITEM_ID = g_reports(i).item_id
                  AND r.USER_ID = g_reports(i).user_id
                  AND r.REPORT_TYPE = g_reports(i).report_type
                  AND TRUNC(r.INCIDENT_DATE) =
                      TRUNC(g_reports(i).incident_date)
                  AND r.REPORT_STATUS IN
                      ('OPEN', 'MATCHED', 'CLAIM_PENDING')
                  AND r.REPORT_ID <> g_reports(i).report_id;

                IF v_duplicates > 0 THEN
                    RAISE_APPLICATION_ERROR(
                        -20030,
                        'Possible duplicate active report: '
                        || 'same user, item, report type, and incident date.'
                    );
                END IF;
            END IF;
        END LOOP;
    END AFTER STATEMENT;

END TRG_REPORT_DUPLICATE_CHECK;
/

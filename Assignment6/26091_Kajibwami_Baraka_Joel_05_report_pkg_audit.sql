-- ========================================
-- Phase 4: Audit Report Package
-- Task 4.1: Add audit_report to report_pkg
-- Test those procedure
-- =========================================

set serveroutput on;

begin
    report_pkg.audit_report(
        systimestamp - interval '30' day
    );
end;
/
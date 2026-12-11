-- =====================================================================
-- Script  : 09_seed_demo_users.sql
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Run as  : CINERATE on XEPDB1   (AFTER the data load: viewers must exist)
-- Purpose : creates the demo accounts through pkg_admin (so the history
--           is written by the triggers), as admin_alice (user 1).
--   viewer_jean      VIEWER     viewer profile 1
--   viewer_grace     VIEWER     viewer profile 2
--   viewer_inactive  VIEWER     viewer profile 5, set INACTIVE (demo step 7)
--   mod_maya         MODERATOR  linked to viewer profile 4 (a moderator is also a viewer)
-- Safe to run again: existing accounts are skipped.
-- =====================================================================
SET DEFINE OFF
SET SERVEROUTPUT ON SIZE UNLIMITED

DECLARE
  v_admin CONSTANT NUMBER := 1;      -- admin_alice, created by 01_schema.sql
  v_id    NUMBER;
  v_msg   VARCHAR2(200);
  v_cnt   NUMBER;

  PROCEDURE add_viewer_account (p_name IN VARCHAR2, p_viewer IN NUMBER) IS
  BEGIN
    SELECT COUNT(*) INTO v_cnt FROM app_users WHERE username = p_name;
    IF v_cnt = 0 THEN
      pkg_admin.create_user(v_admin, p_name, 'VIEWER', p_viewer, v_id);
      DBMS_OUTPUT.PUT_LINE('created ' || p_name || ' (id ' || v_id || ', viewer ' || p_viewer || ')');
    ELSE
      DBMS_OUTPUT.PUT_LINE(p_name || ' already exists: skipped');
    END IF;
  END add_viewer_account;
BEGIN
  add_viewer_account('viewer_jean',     1);
  add_viewer_account('viewer_grace',    2);
  add_viewer_account('viewer_inactive', 5);

  SELECT COUNT(*) INTO v_cnt FROM app_users WHERE username = 'mod_maya' AND viewer_id IS NULL;
  IF v_cnt = 1 THEN
    SELECT app_user_id INTO v_id FROM app_users WHERE username = 'mod_maya';
    pkg_admin.link_viewer(v_admin, v_id, 4);
    DBMS_OUTPUT.PUT_LINE('mod_maya linked to viewer 4');
  END IF;

  SELECT app_user_id INTO v_id FROM app_users WHERE username = 'viewer_inactive';
  pkg_admin.set_user_status(v_admin, v_id, 'INACTIVE', v_msg);
  DBMS_OUTPUT.PUT_LINE(v_msg);
  COMMIT;
END;
/

PROMPT === Accounts ===
SELECT app_user_id, username, role_code, viewer_id, status FROM app_users ORDER BY app_user_id;

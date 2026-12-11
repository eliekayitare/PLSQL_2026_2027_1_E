-- =============================================================
-- Final Project | Phase 14 : ai_setup
-- Author : Keza Edwina | ID: 28073
-- =============================================================
-- Run as  : SYSDBA in sqlplus (record only, do not run in SQL Developer)
-- Purpose : create the READ-ONLY user used by the AI assistant
-- =============================================================

ALTER SESSION SET CONTAINER = XEPDB1;
CREATE USER quake_ai IDENTIFIED BY "<choose_your_password>";
GRANT CREATE SESSION TO quake_ai;
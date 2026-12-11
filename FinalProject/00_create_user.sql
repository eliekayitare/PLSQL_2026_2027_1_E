/*
  Project : Youth Jobs Tracker
  Student : Keza Uluat Kendra (29083)
  Course  : INSY 8311 Database Development with PL/SQL
  File    : 00_create_user.sql
  Purpose : Create the project schema user and the data folder access
  Run as  : system (XEPDB1)
*/

CREATE USER youth_jobs IDENTIFIED BY Youth123
  DEFAULT TABLESPACE users
  QUOTA UNLIMITED ON users;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE TO youth_jobs;

CREATE OR REPLACE DIRECTORY lfs_dir AS '/opt/oracle/lfs_data';

GRANT READ, WRITE ON DIRECTORY lfs_dir TO youth_jobs;
CREATE USER ai_reader IDENTIFIED BY Reader123;

GRANT CREATE SESSION TO ai_reader;

-- =====================================================================
-- Script  : 02_staging_external.sql
-- Project : CineRate - movie rating and recommendation system
-- Student : BARAHIRA SHIMWA ORGAN   ID: 28993
-- Run as  : CINERATE on XEPDB1   (after 00 and 01)
-- Purpose : raw MovieLens files -> EXTERNAL tables (read the files in place)
--           -> STAGING tables (everything as text, nothing can fail).
--           The PL/SQL load (script 04) validates the staging rows and
--           moves the good ones to the production tables.
-- Files   : u.data (tab), u.item / u.user / u.genre / u.occupation (pipe).
--           u.item is ISO-8859-1 text, so the CHARACTERSET clause is used.
-- If you get error KUP-01005 on CHARACTERSET, delete that one line.
-- =====================================================================
SET DEFINE OFF

BEGIN
  FOR t IN (SELECT table_name FROM user_tables
             WHERE table_name IN ('EXT_ML_RATINGS','EXT_ML_ITEMS','EXT_ML_USERS',
                                  'EXT_ML_GENRES','EXT_ML_OCCUPATIONS',
                                  'STG_RATINGS','STG_MOVIES','STG_VIEWERS')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' PURGE';
  END LOOP;
END;
/

-- ---------- External tables (one per raw file) ----------
CREATE TABLE ext_ml_ratings (
  user_id VARCHAR2(20), item_id VARCHAR2(20), rating VARCHAR2(20), ts VARCHAR2(20)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY ml_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET WE8ISO8859P1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY X'09'
    MISSING FIELD VALUES ARE NULL
    (user_id CHAR(20), item_id CHAR(20), rating CHAR(20), ts CHAR(20))
  )
  LOCATION ('u.data')
) REJECT LIMIT UNLIMITED;

CREATE TABLE ext_ml_users (
  user_id VARCHAR2(20), age VARCHAR2(20), gender VARCHAR2(10),
  occupation VARCHAR2(60), zip VARCHAR2(20)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY ml_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET WE8ISO8859P1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY '|'
    MISSING FIELD VALUES ARE NULL
    (user_id CHAR(20), age CHAR(20), gender CHAR(10), occupation CHAR(60), zip CHAR(20))
  )
  LOCATION ('u.user')
) REJECT LIMIT UNLIMITED;

CREATE TABLE ext_ml_items (
  item_id VARCHAR2(20), title VARCHAR2(300), release_date VARCHAR2(30),
  video_release_date VARCHAR2(30), imdb_url VARCHAR2(500),
  g00 VARCHAR2(5), g01 VARCHAR2(5), g02 VARCHAR2(5), g03 VARCHAR2(5), g04 VARCHAR2(5),
  g05 VARCHAR2(5), g06 VARCHAR2(5), g07 VARCHAR2(5), g08 VARCHAR2(5), g09 VARCHAR2(5),
  g10 VARCHAR2(5), g11 VARCHAR2(5), g12 VARCHAR2(5), g13 VARCHAR2(5), g14 VARCHAR2(5),
  g15 VARCHAR2(5), g16 VARCHAR2(5), g17 VARCHAR2(5), g18 VARCHAR2(5)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY ml_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET WE8ISO8859P1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY '|'
    MISSING FIELD VALUES ARE NULL
    (item_id CHAR(20), title CHAR(300), release_date CHAR(30),
     video_release_date CHAR(30), imdb_url CHAR(500),
     g00 CHAR(5), g01 CHAR(5), g02 CHAR(5), g03 CHAR(5), g04 CHAR(5),
     g05 CHAR(5), g06 CHAR(5), g07 CHAR(5), g08 CHAR(5), g09 CHAR(5),
     g10 CHAR(5), g11 CHAR(5), g12 CHAR(5), g13 CHAR(5), g14 CHAR(5),
     g15 CHAR(5), g16 CHAR(5), g17 CHAR(5), g18 CHAR(5))
  )
  LOCATION ('u.item')
) REJECT LIMIT UNLIMITED;

CREATE TABLE ext_ml_genres (
  genre_name VARCHAR2(40), genre_id VARCHAR2(10)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY ml_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET WE8ISO8859P1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY '|'
    MISSING FIELD VALUES ARE NULL
    (genre_name CHAR(40), genre_id CHAR(10))
  )
  LOCATION ('u.genre')
) REJECT LIMIT UNLIMITED;

CREATE TABLE ext_ml_occupations (
  occupation_name VARCHAR2(60)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY ml_dir
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET WE8ISO8859P1
    NOBADFILE NOLOGFILE NODISCARDFILE
    FIELDS TERMINATED BY '|'
    MISSING FIELD VALUES ARE NULL
    (occupation_name CHAR(60))
  )
  LOCATION ('u.occupation')
) REJECT LIMIT UNLIMITED;

-- ---------- Staging tables (all text; processed = 'N' until loaded) ----------
CREATE TABLE stg_viewers (
  row_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_stg_viewers PRIMARY KEY,
  user_id    VARCHAR2(20), age VARCHAR2(20), gender VARCHAR2(10),
  occupation VARCHAR2(60), zip VARCHAR2(20),
  processed  CHAR(1) DEFAULT 'N' NOT NULL
);

CREATE TABLE stg_movies (
  row_id     NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_stg_movies PRIMARY KEY,
  item_id    VARCHAR2(20), title VARCHAR2(300), release_date VARCHAR2(30),
  video_release_date VARCHAR2(30), imdb_url VARCHAR2(500),
  g00 VARCHAR2(5), g01 VARCHAR2(5), g02 VARCHAR2(5), g03 VARCHAR2(5), g04 VARCHAR2(5),
  g05 VARCHAR2(5), g06 VARCHAR2(5), g07 VARCHAR2(5), g08 VARCHAR2(5), g09 VARCHAR2(5),
  g10 VARCHAR2(5), g11 VARCHAR2(5), g12 VARCHAR2(5), g13 VARCHAR2(5), g14 VARCHAR2(5),
  g15 VARCHAR2(5), g16 VARCHAR2(5), g17 VARCHAR2(5), g18 VARCHAR2(5),
  processed  CHAR(1) DEFAULT 'N' NOT NULL
);

CREATE TABLE stg_ratings (
  row_id    NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_stg_ratings PRIMARY KEY,
  user_id   VARCHAR2(20), item_id VARCHAR2(20), rating VARCHAR2(20), ts VARCHAR2(20),
  processed CHAR(1) DEFAULT 'N' NOT NULL
);

PROMPT === Check: the external tables can read the files (expect 100000 / 1682 / 943 / 19 / 21) ===
SELECT (SELECT COUNT(*) FROM ext_ml_ratings)     AS ratings_file,
       (SELECT COUNT(*) FROM ext_ml_items)       AS items_file,
       (SELECT COUNT(*) FROM ext_ml_users)       AS users_file,
       (SELECT COUNT(*) FROM ext_ml_genres)      AS genres_file,
       (SELECT COUNT(*) FROM ext_ml_occupations) AS occupations_file
  FROM dual;

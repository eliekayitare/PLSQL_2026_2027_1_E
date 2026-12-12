CREATE TABLE Agency (
 Agency_id VARCHAR2(20) PRIMARY KEY,
 Agency_name VARCHAR2(100) NOT NULL,
 Agency_url VARCHAR2(200) );
 COMMIT;

CREATE TABLE App_user(
 User_id NUMBER PRIMARY KEY,
 User_name VARCHAR2(50) NOT NULL UNIQUE,
 Role VARCHAR2(25) NOT NULL, 
 Agency_id VARCHAR2(20),
 Status VARCHAR2(10) DEFAULT 'ACTIVE' NOT NULL, 
 CONSTRAINT fk_Agency FOREIGN KEY (Agency_id) REFERENCES Agency(Agency_id),
 CONSTRAINT chk_Role CHECK (Role IN ('Administrator','Agency Planner','Regulator Officer','Commuter')),
 CONSTRAINT chk_Status CHECK (Status IN ('ACTIVE','INACTIVE')),
 CONSTRAINT Agency_Planner_needs_Agency
 CHECK (Role <> 'Agency Planner' OR Agency_id IS NOT NULL));
COMMIT;
 
CREATE TABLE Service_Calender (
 Service_id VARCHAR2(30) PRIMARY KEY,
 Start_date DATE NOT NULL,
 End_date DATE NOT NULL,
 Monday NUMBER (1) DEFAULT 0 NOT NULL,
 Tuesday NUMBER(1) DEFAULT 0 NOT NULL,
 Wednesday NUMBER(1) DEFAULT 0 NOT NULL,
 Thursday NUMBER (1) DEFAULT 0 NOT NULL,
 Friday NUMBER (1) DEFAULT 0 NOT NULL,
 Saturday NUMBER (1) DEFAULT 0 NOT NULL,
 Sunday NUMBER(1) DEFAULT 0 NOT NULL,
 CONSTRAINT Scv_dates_ok CHECK (Start_date <= End_date),
 CONSTRAINT Svc_days_ok CHECK (Monday IN (0,1) AND Tuesday IN (0,1) AND  Wednesday IN (0,1) AND Thursday IN (0,1) AND  Friday IN (0,1) AND Saturday IN (0,1) AND Sunday IN (0,1)));
 COMMIT;

CREATE TABLE Route (
 Route_id VARCHAR2(30) PRIMARY KEY,
 Agency_id VARCHAR2(20) NOT NULL REFERENCES Agency(Agency_id),
 Route_name VARCHAR2(200),
 Route_type NUMBER(2) DEFAULT 3,
 CONSTRAINT chk_Route_type CHECK (Route_type=3));
 COMMIT;
 
 
CREATE TABLE Stop (
 Stop_id VARCHAR2(30) PRIMARY KEY,
 Stop_name VARCHAR2(200),
 Stop_lat NUMBER(10,6) CHECK (Stop_lat BETWEEN -90 AND 90),
 Stop_lon NUMBER(10,6) CHECK (Stop_lon BETWEEN -180 AND 180));
 COMMIT;
 
CREATE TABLE Trip (
 Trip_id VARCHAR2(40) PRIMARY KEY,
 Route_id VARCHAR2(30) NOT NULL REFERENCES Route(Route_id),
 Service_id VARCHAR2(30) NOT NULL REFERENCES Service_Calender(Service_id),
 Headsign VARCHAR2(200),
 Direction_id NUMBER(1) CHECK (Direction_id IN (0,1)));
 COMMIT;
 
CREATE TABLE Stop_Time (
 Trip_id VARCHAR2(40) NOT NULL REFERENCES Trip(Trip_id),
 Stop_Sequence NUMBER(4) NOT NULL,
 Stop_id VARCHAR2(30) NOT NULL REFERENCES Stop(Stop_id),
 Arrival_secs NUMBER(7) NOT NULL,
 Departure_secs NUMBER(7) NOT NULL,
 CONSTRAINT pk_Stop_Time PRIMARY KEY (Trip_id, Stop_Sequence),
 CONSTRAINT arr_bafore_dep CHECK (Arrival_secs <= Departure_secs));
 COMMIT;
 
CREATE TABLE Frequency (
 Trip_id VARCHAR2(40) NOT NULL REFERENCES Trip(Trip_id),
 Start_secs NUMBER(7) NOT NULL,
 End_secs NUMBER(7) NOT NULL,
 Headway_secs NUMBER(5) NOT NULL,
 CONSTRAINT pk_frequency PRIMARY KEY (Trip_id, Start_secs),
 CONSTRAINT freq_window_ok CHECK (Start_secs < End_secs),
 CONSTRAINT headway_ok CHECK (Headway_secs BETWEEN 60 AND 3600));
 COMMIT;
 
CREATE TABLE Route_Shape (
 Shape_id VARCHAR2(30) NOT NULL,
 Shape_seq NUMBER(6) NOT NULL,
 Shape_lat NUMBER(10,6) NOT NULL,
 Shape_lon NUMBER(10,6) NOT NULL,
 CONSTRAINT pk_route_shape PRIMARY KEY (Shape_id,Shape_seq)); 
 COMMIT;
 
CREATE TABLE Fare_Attribute (
 Fare_id VARCHAR2(30) PRIMARY KEY,
 Agency_id VARCHAR2(20) NOT NULL REFERENCES Agency(Agency_id),
 Price NUMBER(10,2) NOT NULL CHECK (Price >=0),
 Currency VARCHAR2(3) DEFAULT 'RWF',
 Payment_method NUMBER(1),
 Transfers NUMBER(1));
 COMMIT;
 
CREATE TABLE Fare_rule (
 Fare_id VARCHAR2(30) NOT NULL REFERENCES Fare_Attributes (Fare_id),
 Route_id VARCHAR2(30)  NOT NULL REFERENCES Route (Route_id),
 CONSTRAINT pk_Fare_rule PRIMARY KEY (Fare_id,Route_id));
 COMMIT;
 
CREATE TABLE Fare_change_request (
 Request_id NUMBER PRIMARY KEY,
 Fare_id  VARCHAR2(30) NOT NULL,
 Old_price NUMBER(10,2) NOT NULL,
 New_price NUMBER(10,2) NOT NULL,
 Agency_Planner_id NUMBER NOT NULL, 
 Regulator_Officer_id  NUMBER,
 Status VARCHAR2(10) DEFAULT 'PENDING' NOT NULL, 
 Created_at TIMESTAMP DEFAULT SYSTIMESTAMP,
 CONSTRAINT fk_fcr_fare FOREIGN KEY (Fare_id) REFERENCES Fare_Attribute (Fare_id),
 CONSTRAINT fk_fcr_Agency_Planner FOREIGN KEY (Agency_Planner_id ) REFERENCES App_user( User_id),
 CONSTRAINT fk_fcr_Regulator_Officer FOREIGN KEY (Regulator_Officer_id ) REFERENCES App_user( User_id),
 CONSTRAINT chk_fcr_Status CHECK (Status IN ('PENDING','APPROVED','REJECTED')));
 COMMIT;
 
CREATE TABLE Audit_log (
 Log_id NUMBER PRIMARY KEY,
 Table_name VARCHAR2(30) NOT NULL,
 Record_key VARCHAR2(100),
 Action VARCHAR2(10) NOT NULL,
 Old_value VARCHAR2(500),
 New_value VARCHAR2(500),
 Changed_by VARCHAR2(50),
 Changed_at TIMESTAMP DEFAULT SYSTIMESTAMP );
 COMMIT;

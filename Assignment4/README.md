# AUCA Registrar Module — PL/SQL Project (Assignment 4)

**Course:** INSY 8311 – Database Development with PL/SQL  
**Author:** Buregeya Teta Samuella ID: 28288
**Database Schema:** `lecturer` user on `XEPDB1`  

---

## 1. Overview
This project replaces manual `INSERT` and `UPDATE` statements in the AUCA registrar's Office with a structured PL/SQL module of stored functions and procedures. Every enrollment, score entry, and GPA recalculation passes through central validation rules (`R1`–`R9`) and writes an audit trail to `REGISTRAR_LOG`.

---

## 2. How the Module Is Organised
The scripts are numbered so they run in order on a clean database without errors[cite: 21]:

```text
Assignment4/
├── 01_setup_and_baseline.sql                           # Phase 0: Creates REGISTRAR_LOG, sequence, and runs 3 baseline SQL queries
├── 02_functions.sql                                    # Phase 1: 5 read-only helper functions + SQL verification queries
├── 03_procedures.sql                                   # Phase 2: 5 core procedures for logging, rounding, enrolling, grading, and GPA
├── 04_batch_and_reports.sql                            # Phase 3: Batch GPA recalculation and cursor-based course reports
├── 05_registration_day_test.sql                        # Phase 4: End to end single-transaction test ending with ROLLBACK
├── README.md                                           # Project documentation and design notes
└── 28288_buregeya_teta_samuella_assignment4.pdf        # Full code, execution screenshots, and T1–T15 test table
# Data cleaning decisions

Each line says what I found, what I decided, and why.

## Checks that found no problem
- Household IDs: no duplicates, none missing (15,054 households).
- Person IDs: no duplicates, none missing (62,110 persons).
- Every person and poverty row belongs to a household.
- Household size is between 1 and 16, so it fits my rule of 1 to 20.
- District codes: all 30 exist in my district table.
- Poverty status codes: 1 = extremely poor, 2 = poor, 3 = not poor. My classify function agrees with the data on all 15,054 households.

## Problems found and my decisions

1. Age above 110
   - Found: 1 person (household 307523, person 1) aged 117.
   - Decision:reject with reason BAD_AGE 
   - Why: we don't know the real age, so we cannot correct it. Guessing a new age would be inventing data. So the row goes to LOAD_REJECT with the reason BAD_AGE, and we keep it there instead of deleting it

2. Very high consumption values
   - Found: the maximum is 36,861,830, about 2.5 times the 99.9th percentile (14,742,034).
   - Decision: keep
   - Why:poverty is decided by comparing consumption to a line (560,127 or 356,432). A very rich household is "not poor" whatever its exact number is, so keeping it doesn't change who is poor. Removing it would change the data without a good reason.

3. Missing education level
   - Found: 9,710 persons have no education level. All of them answered "No" to "ever been to school".
   - Decision: load them as level 0, "No schooling", and do not reject them.
   - Why: the missing value means they never attended school, so it is real information.

4. Sex codes
   - Found: the data uses 1 and 2.
   - Decision: 1 becomes MALE and 2 becomes FEMALE during the load.

## Choices about columns
- Consumption stored in my database: SOL_JAN 
- Why: NISR compares this number to the poverty line (560,127) to decide who is poor. Your classify function also uses it, and it matched the data's own poverty code on all 15,054 households. So SOL_JAN is the number that actually decides poverty. CONS1 is the total for the whole household, and a big household would always look richer than a small one.

- Water source: s5cq3. A source counts as clean when it is piped, a borehole, a protected spring or well, rain water, a tanker truck or bottled water. My reasons are in 02_lookup_data.sql.
- Lighting source: s5cq16.

### 3. Data Loading and Validation

**3.1 Loading CSV Files into Staging Tables**

The four CSV files were first imported into staging tables in the Oracle database. Staging tables were used as temporary storage areas to hold the raw data before processing and loading it into the main database tables.

After importing the files, the number of records in each staging table was checked against the NISR data description to ensure that all records were imported correctly.

The following row counts were verified:

- CSV File 1: 15,054 records
- CSV File 2: 15,054 records
- CSV File 3: 62,110 records
- CSV File 4: 225,810 records

The row counts matched the expected values provided in the NISR data description, confirming that the CSV files were successfully imported into the staging tables.

**3.2 Household Data Loading**

After successfully importing the CSV files, the household data was loaded using the PL/SQL package procedure `pkg_load.load_households`.

The procedure processed the household records and produced the following results:

| Description | Number of Records |
|---|---:|
| Total records read | 15,054 |
| Records successfully loaded | 15,054 |
| Records rejected | 0 |

The results show that all 15,054 household records were successfully processed and loaded into the target table. No records were rejected during the loading process.

This indicates a successful household data loading operation, with a 100% loading success rate.

### Person Data Cleaning Decision

The only rejected person record belongs to household **307523**. This person is the household head and also the only member of the household. The household record was retained in the clean household data, but the person record was excluded from the clean person data because it did not meet the age validation rule. As a result, household 307523 has no corresponding person record in the clean data.
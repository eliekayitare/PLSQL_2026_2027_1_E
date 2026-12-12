VISITRWANDA INTELLIGENCE — SELECTED UN-CLEANED STAGING DATA

Main source: Rwanda Establishment Census 2023, National Institute of Statistics of Rwanda (NISR).
The original Stata file contained 269,326 rows and 68 variables. This staging extract retains establishments with ISIC major activity code 9 (Accommodation and Food Service Activities).

Rows in this extract: 61947
Columns: 41

IMPORTANT SCOPE NOTE
This is an establishment/business dataset, not a tourist-arrival dataset. It can support analysis of Rwanda's accommodation and food-service business landscape (location, status, size, workforce, formality, registration and related characteristics). It cannot alone support monthly/seasonal visitor-arrival prediction. The park-visits CSV in the original ZIP has only 20 annual observations (2005–2024), so it is not merged into this staging extract.

COLUMN SELECTION
Location: province_code, district_code, village_type_code, working_place_code.
Business status/profile: working_status_code, institutional_sector_code, owner_nationality_code, legal_status_code, establishment_type_code, isic_major_activity_code, establishment_size_code, formality_code.
Management: manager_sex_code, manager_age, owner_sex_code, owner_age.
Employment: rwandan_male_staff, rwandan_female_staff, rwandan_total_staff, foreign_male_staff, foreign_female_staff, foreign_total_staff, total_male_staff, total_female_staff, total_staff.
Business operation/finance: annual_turnover_category_2022, employed_capital_category, year_started_operation, start_year_group_code.
Registration/tax/foreign trade indicators: registered_sector_flag, rssb_registration_flag, rdb_registration_flag, rra_registration_flag, foreign_goods_transactions_flag, foreign_services_transactions_flag, vat_flag, payee_tax_flag, income_tax_flag, trading_license_tax_flag, has_tin_flag.

Coded columns retain NISR numeric category codes. Use the NISR data dictionary/questionnaire before converting codes into text descriptions.

INTENTIONALLY INTRODUCED TEST ISSUES
- Negative total_staff values in a small sample of rows.
- year_started_operation set to 1800 in a small sample of rows.
- Some district_code values set to NULL.
- 25 duplicate source records appended.
The source already contained missing values in some fields; not all missing values are errors because some questions are conditional/not applicable.

This is a training copy. The original uploaded ZIP was not overwritten.

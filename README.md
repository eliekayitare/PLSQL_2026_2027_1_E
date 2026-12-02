
Kavumbagu Kenny David 
28373

Module 2.0 organises the registrar operations into four packages: REG_CONSTANTS_PKG, REG_UTIL_PKG, REGISTRAR_PKG and REPORT_PKG. Routines that work on the same subject now sit together, and a rule or value that several of them need is defined once. The seven scripts run in a fixed order, because each package depends on the ones built before it.

Phase 1 – REG_CONSTANTS_PKG

The package holds the shared values for grading, GPA, tuition and score validation, along with the other business rules. Without it, the same grade boundary or currency code would appear as a literal in every routine, and a change would mean finding each copy.

Phase 2 – REG_UTIL_PKG

It provides reusable functions for grading, rounding scores, formatting names, checking available seats and displaying RWF amounts.

Phase 3 – REGISTRAR_PKG

No section written. The package is named in the introduction and owns 04_registrar_pkg.sql in the run order, but the report never describes it.

Phase 4 – REPORT_PKG

The package calculates tuition and generates student transcripts and course reports. All ten tuition comparisons matched the baseline results.

Phase 5.1 – Integration Test

The test runs P1–P12 and then rolls back, so the database returns to the state it held before the test started. The screenshots confirm 75 enrollments remain. Evidence is still missing for part of the run: the screenshots of P1–P12 and of the expected log count.

Phase 5.2 – Package Management

The script checks package validity and dependencies, recompiles the registrar package body, and searches for old standalone routines. It found seven package objects.
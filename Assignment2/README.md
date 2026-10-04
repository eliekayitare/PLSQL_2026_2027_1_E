# Section A: Advanced SQL Recap

## Student Information
* **Name:** Isano Manyovu Prince
* **Student ID:** 29762
* **Course:** INSY 8311 – Database Development with PL/SQL
* **Branch:** `29762_isano_manyovu_prince_assignment2`

 ## Section A: SQL Recap

### Approach Used
* **Part (a):** I used a `LEFT JOIN` with `DEPARTMENTS` and `EMPLOYEES` to ensure every department appears, combined with `COUNT`, `SUM`, `NVL`, and `ROUND`. To avoid incorrect employee aggregation, I used a correlated inline subquery to count courses separately, then ordered the final result by total salary descending.
* **Part (b):** I joined `DEPARTMENTS` and `EMPLOYEES`, then used `GROUP BY` and a `HAVING` clause (`SUM(e.salary) > d.budget`) to filter only the departments whose salary expenses exceed their budget.

### Key Question: Why joining EMPLOYEES and COURSES directly to DEPARTMENTS gives wrong counts
Joining both `EMPLOYEES` and `COURSES` directly to `DEPARTMENTS` in a single multi-table join creates a Cartesian product (fan trap). This causes employee rows and course rows to multiply against each other, resulting in heavily inflated, incorrect aggregate counts and salary sums.

### Challenges Faced & Lessons Learned
* **Challenge:** Preventing row multiplication when aggregating multiple independent child tables (employees and courses) at the same time.
* **Lesson Learned:** Using scalar correlated subqueries for independent lookups (like counting courses) keeps aggregate totals accurate without distorting main table joins.

## Section B: PL/SQL Fundamentals
##B1
### Approach Used
* **Part (a):** Implemented an anonymous PL/SQL block utilizing `%TYPE` anchor declarations to dynamically bind local variables to database table columns, ensuring data type consistency and schema maintainability.
* **Part (b):** Incorporated conditional control structures (`IF-THEN-ELSIF`) and explicit exception handling blocks (`NO_DATA_FOUND` and `OTHERS`) to validate business logic and manage runtime errors gracefully.

### Key Question: Why Use Anchor Declarations (%TYPE) Instead of Hardcoded Data Types
Using hardcoded data types (such as `VARCHAR2(50)` or `NUMBER`) creates tight coupling with the underlying database schema. If a column's size or definition changes later, hardcoded variables can cause compilation issues or runtime truncation errors, whereas `%TYPE` automatically synchronizes with the database column definition.

### Challenges Faced & Lessons Learned
* **Challenge:** Handling unexpected runtime exceptions that would otherwise abruptly terminate script execution and obscure the root cause of failures.
* **Lesson Learned:** Integrating robust exception-handling sections (`EXCEPTION WHEN ... THEN`) enables the program to catch specific errors, output meaningful diagnostic messages using `DBMS_OUTPUT.PUT_LINE`, and ensure clean execution flow.

## Section B2: PL/SQL Control Structures (Loops and Conditional Logic)

### Approach Used
* **Part (a):** Implemented conditional branching using `IF-THEN-ELSIF-ELSE` structures to evaluate specific business rules (such as salary grade categorizations or performance brackets) against individual record values.
* **Part (b):** Utilized a `FOR` loop combined with explicit cursor queries to iterate sequentially through database records, enabling batch processing and cumulative calculations row by row.

### Key Question: Difference Between Basic Loops, WHILE Loops, and FOR Loops in PL/SQL
* **Basic Loop:** Executes an infinite loop until an explicit `EXIT` or `EXIT WHEN` condition is met; useful when the exact number of iterations is unknown beforehand.
* **WHILE Loop:** Evaluates a boolean condition *before* each iteration; if the condition is false initially, the loop body never executes.
* **FOR Loop:** Automatically manages a counter variable, bounds, and termination, making it ideal for iterating a fixed number of times or directly processing query result sets cleanly.

### Challenges Faced & Lessons Learned
* **Challenge:** Managing loop termination and avoiding infinite execution loops when conditions fail to update properly.
* **Lesson Learned:** Ensuring that loop counter variables increment correctly or leveraging cursor `FOR` loops—which handle opening, fetching, and closing automatically—significantly reduces logic errors.

## Section B3: PL/SQL Cursors and Error Handling

### Approach Used
* **Part (a):** Declared an explicit cursor to retrieve a multi-row result set, then managed the execution lifecycle explicitly using `OPEN`, `FETCH` into record variables, and `CLOSE` statements within a loop.
* **Part (b):** Integrated comprehensive exception handling blocks (`EXCEPTION WHEN NO_DATA_FOUND`, `TOO_MANY_ROWS`, and `OTHERS`) to intercept runtime exceptions and log custom error messages via `DBMS_OUTPUT`.

### Key Question: Why Use Explicit Cursors Instead of Implicit Select-Into Queries
Implicit queries (`SELECT ... INTO`) work efficiently when you are guaranteed to retrieve exactly one row. However, if a query returns zero rows or multiple rows, it triggers unhandled runtime exceptions (`NO_DATA_FOUND` or `TOO_MANY_ROWS`). Explicit cursors provide fine-grained control over multi-row result sets, allowing row-by-row processing and safer state management.

### Challenges Faced & Lessons Learned
* **Challenge:** Preventing unhandled cursor exceptions from crashing the procedure when query datasets were unexpectedly empty.
* **Lesson Learned:** Checking cursor attributes like `%NOTFOUND` immediately after fetch operations ensures that loops terminate gracefully before processing uninitialized record data.

## Section C1: Employee Commission Checker

### Approach Used
* Queried employee salaries and commissions using `SELECT ... INTO`.
* Handled potential `NULL` commissions using `NVL`.
* Used `IF-ELSIF-ELSE` logic to evaluate salary tiers and calculate total earnings.

### Key Question: Why Use Conditional Control Structures?
They allow sequential evaluation of different business rules so records can be categorized into precise brackets cleanly.

### Challenges & Lessons Learned
* **Challenge:** Preventing `NULL` values from breaking mathematical calculations.
* **Lesson Learned:** Using `NVL` ensures calculations and comparisons evaluate safely.

## Section C2: Course Availability Check

### Approach Used
* Queried maximum seat limits and counted active enrollments using `SELECT ... INTO` and `COUNT(*)`.
* Applied percentage-based occupancy formulas with conditional branches to classify course status.

### Key Question: Why Use Proportional Thresholds?
They provide dynamic operational categorization rather than rigid static limits as dataset sizes change.

### Challenges & Lessons Learned
* **Challenge:** Ensuring numeric types matched cleanly during fractional calculations.
* **Lesson Learned:** Proper variable typing prevents implicit conversion errors during runtime.

## Section C3: Student Age Check

### Approach Used
* Retrieved student birth and enrollment dates using `SELECT ... INTO`.
* Calculated exact age using `MONTHS_BETWEEN` and extracted enrollment years with `EXTRACT`.
* Used conditional statements to categorize age brackets and verify cohort years.

### Key Question: How Do Date Functions Help?
Built-in date functions abstract complex calendar math, making age and interval calculations straightforward.

### Challenges & Lessons Learned
* **Challenge:** Dealing with decimals in date-difference calculations.
* **Lesson Learned:** Wrapping date arithmetic in `TRUNC()` ensures clean integer comparisons.

## Section D1: Basic Explicit Cursors

### Approach Used
* Declared an explicit cursor to query records from database tables.
* Opened, fetched rows iteratively using a loop, and closed the cursor properly.
* Processed and displayed fetched record details using `DBMS_OUTPUT`.

### Key Question: Why Use Explicit Cursors Instead of Implicit Cursors?
Explicit cursors give developers full control over multi-row result sets, allowing row-by-row inspection and custom loop management when handling queries that return more than one row.

### Challenges & Lessons Learned
* **Challenge:** Ensuring the cursor is properly closed to prevent memory leaks.
* **Lesson Learned:** Always managing the `OPEN`, `FETCH`, and `CLOSE` lifecycle explicitly ensures optimal resource utilization.

## Section D2: Cursor with Parameters

### Approach Used
* Defined an explicit cursor accepting parameters to filter data dynamically upon opening.
* Passed specific argument values during execution.
* Iterated through the filtered dataset to print targeted results.

### Key Question: What Are the Benefits of Parameterized Cursors?
Parameterized cursors allow the same cursor definition to be reused with different criteria, avoiding code duplication and making queries more dynamic and efficient.

### Challenges & Lessons Learned
* **Challenge:** Matching parameter data types correctly between the cursor declaration and the invocation call.
* **Lesson Learned:** Defining precise data types ensures the cursor receives values correctly without implicit conversion overhead.

## Section D3: Cursor FOR Loops

### Approach Used
* Implemented a cursor `FOR` loop to automatically handle opening, fetching, and closing behind the scenes.
* Processed record rows directly within the loop block without requiring manual fetch statements.
* Outputted formatted summaries for each retrieved database record.

### Key Question: How Do Cursor FOR Loops Simplify Code Maintenance?
Cursor `FOR` loops eliminate boilerplate code by handling the cursor lifecycle (`OPEN`, `FETCH`, `CLOSE`) and record declarations automatically, reducing the risk of infinite loops or unclosed cursors.

### Challenges & Lessons Learned
* **Challenge:** Remembering that record variables are implicitly declared, which can cause confusion if custom variables are expected.
* **Lesson Learned:** Letting PL/SQL handle record scoping automatically results in cleaner, more readable, and less error-prone code blocks.

## Section E1: Basic LOOP (Tuition Fee Calculator)

### Approach Used
* Iterated sequentially through course IDs starting from 101 using a basic `LOOP ... EXIT WHEN` structure.
* Handled missing course records gracefully with standard exception blocks.
* Accumulated running totals of credits and tuition, exiting once the 15-credit threshold was reached.

### Key Question: When Is a Basic Loop Preferred Over Other Loop Types?
Basic loops are ideal when the exact iteration count is unknown beforehand and the loop body must execute at least once before evaluating a specific exit condition.

### Challenges & Lessons Learned
* **Challenge:** Skipping non-existent course IDs cleanly without halting program execution.
* **Lesson Learned:** Wrapping `SELECT ... INTO` statements inside local exception handlers ensures missing records are bypassed smoothly.

## Section E2: WHILE Loop (Department Salary Report)

### Approach Used
* Queried employee records directly from the `employees` table filtering by the Computer Science department.
* Utilized an explicit cursor combined with a `WHILE` loop to iterate through the result set row by row.
* Aggregated total salaries, tracked high and low earners based on salary thresholds, and identified the highest-paid employee.

### Key Question: What Is the Primary Role of a WHILE Loop in Processing Datasets?
A `WHILE` loop checks its condition prior to each iteration, making it perfect for dynamic dataset processing where execution continues as long as a boolean expression remains true.

### Challenges & Lessons Learned
* **Challenge:** Matching schema-specific column definitions correctly for department filtering.
* **Lesson Learned:** Directly querying the department column matching your table schema ensures fast compilation and avoids join identifier errors.

## Section E3: FOR Loop (Academic Performance Table)

### Approach Used
* Implemented a numeric `FOR` loop across student ID ranges from 1001 to 1010.
* Integrated nested `CASE` statements to evaluate student GPAs into academic honor classifications and active enrollments into course loads.
* Outputted formatted table rows alongside cumulative summary counts.

### Key Question: How Do Numeric FOR Loops Simplify Iteration?
Numeric `FOR` loops automatically manage counter increments and upper/lower bounds checking, completely eliminating infinite loop risks and reducing boilerplate code.

### Challenges & Lessons Learned
* **Challenge:** Formatting multi-column text alignments cleanly for output displays.
* **Lesson Learned:** Utilizing padding functions like `RPAD` ensures text-based terminal reports align neatly across varying string lengths.

## Section F1: Combined Challenge (Employee Profile Report)

### Approach Used
* Leveraged `%ROWTYPE` declarations to fetch complete employee records and computed employee tenure dynamically using `MONTHS_BETWEEN`.
* Applied multi-criteria conditional branching (`IF-ELSIF-ELSE` and `CASE`) to handle service status classifications, pay grade brackets, and salary raise recommendations.
* Processed departmental peer comparisons and aggregated highest salaries using an embedded cursor `FOR` loop.

### Key Question: Why Integrate Multiple PL/SQL Constructs in a Single Block?
Combining cursors, row types, conditional structures, and iterative loops enables developers to build powerful, self-contained business logic blocks capable of managing sophisticated transactional reporting requirements efficiently.

### Challenges & Lessons Learned
* **Challenge:** Ensuring all table field references match the exact schema column designations (such as department name strings) during row fetching.
* **Lesson Learned:** Structuring integrated blocks with proper scalar typing and robust exception safety guarantees reliable data output across complex reporting queries.

## Section G1: Plain SQL Query vs. PL/SQL (Department Salary Report)

### Approach Used
* Authored a single optimized plain SQL query utilizing aggregate functions, conditional `CASE` statements, and scalar subqueries.
* Extracted exact departmental statistics (total headcount, salary bills, averages, threshold counts, and top earner details) matching the E2 procedural report.

### Key Question: Which Approach Should You Use in Practice, and Why?
In practice, **plain SQL queries** should be used for data aggregation and reporting whenever possible because the relational database engine executes set-based operations significantly faster and with far less overhead than procedural PL/SQL loops. PL/SQL should instead be reserved for complex multi-step procedural logic, validation checks, and transactional DML workflows.

### Side-by-Side Comparison & Verification
* **E2 Output (PL/SQL Procedural Loop):** Processes records iteratively row-by-row inside a cursor loop, which is useful when custom step-by-step logging or conditional business manipulation is required during iteration.
* **G1 Output (Plain SQL Aggregation):** Computes all figures in a single declarative statement, leveraging optimized database execution plans for instantaneous reporting.
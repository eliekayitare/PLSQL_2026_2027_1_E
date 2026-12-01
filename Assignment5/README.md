Names: Abijuru Annabelle Marie Pierre
 ID: 28929
Course: INSY 8311 – Database Development with PL/SQL


1. Package Dependencies

The four packages depend on each other as follows:

reg_constants_pkg has no dependencies.

reg_util_pkg depends on reg_constants_pkg.

registrar_pkg and report_pkg depend on reg_constants_pkg and reg_util_pkg.

registrar_pkg and report_pkg do not depend on each other.

Therefore, the packages are created in this order:

reg_constants_pkg

reg_util_pkg

registrar_pkg

report_pkg

Phase 1:
reg_constants_pkg has no body because it only contains constants. If a constant changes, the specification must be recompiled, which may invalidate dependent packages.
phase 3:The initialization section runs once per session when the package is first used. It does not run again in the same session, but it runs again in a new session.
phase 5:ROLLBACK undoes database changes but does not reset package variables. The session counters remain unchanged until reset_session is called or a new session starts.
Changing a package body does not normally invalidate callers because the specification remains unchanged. Changing the specification may invalidate dependent programs, which must be recompiled.

The lesson learned is how packages organize related code, how public and private elements work, how constants make code easier to maintain, and how overloading allows procedures to have the same name with different parameters. I also learned that ROLLBACK does not reset package variables.

The challenges i faced Correcting an Unknown Command error caused by an incorrectly written comment.

Formatting function results to make them easier to read.

My database had 70 enrollments instead of 75, which caused some test results to differ from the expected results.

Removing only the 12 procedures and functions from Assignment 4 to avoid affecting other database objects.



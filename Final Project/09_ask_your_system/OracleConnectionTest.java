
import java.sql.*;
import java.util.Set;
import java.util.Locale;

public class OracleConnectionTest {

    private static final Set<String> ALLOWED_VIEWS = Set.of(
        "AI_SYSTEM_OVERVIEW",
        "AI_NANNY_SUMMARY",
        "AI_JOB_SUMMARY",
        "AI_APPLICATION_SUMMARY",
        "AI_EMPLOYMENT_SUMMARY",
        "AI_MONTHLY_RECRUITMENTS",
        "AI_SERVICE_SUMMARY"
    );

    private static final String DB_URL =
        "jdbc:oracle:thin:@localhost:1521/XEPDB1";

    public static void main(String[] args) {

        if (args.length == 2 &&
            args[0].equalsIgnoreCase("VIEW")) {

            readApprovedView(args[1]);
            return;
        }

        if (args.length == 2 &&
            args[0].equalsIgnoreCase("REPORT")) {

            runSystemReport(args[1]);
            return;
        }

        System.err.println(
            "Usage: VIEW <approved_view> or REPORT <admin_user_id>"
        );

        System.exit(1);
    }

    private static void readApprovedView(String requestedView) {

        String viewName =
            requestedView.toUpperCase(Locale.ROOT);

        if (!ALLOWED_VIEWS.contains(viewName)) {
            System.err.println("Access denied: view is not approved.");
            System.exit(1);
            return;
        }

        String username = "NANNY_AI_READER";

        String password =
            System.getenv("NANNY_AI_READER_DB_PASSWORD");

        if (password == null || password.isBlank()) {
            System.err.println("AI database password is missing.");
            System.exit(1);
            return;
        }

        String sql =
            "SELECT * FROM NANNYCONNECT." + viewName;

        try (
            Connection connection =
                DriverManager.getConnection(
                    DB_URL, username, password
                );

            Statement statement =
                connection.createStatement();

            ResultSet result =
                statement.executeQuery(sql)
        ) {

            ResultSetMetaData metadata =
                result.getMetaData();

            int columnCount =
                metadata.getColumnCount();

            System.out.println("VIEW: " + viewName);

            for (int i = 1; i <= columnCount; i++) {

                System.out.print(metadata.getColumnName(i));

                if (i < columnCount) {
                    System.out.print(" | ");
                }
            }

            System.out.println();

            while (result.next()) {

                for (int i = 1; i <= columnCount; i++) {

                    String value = result.getString(i);

                    System.out.print(
                        value == null
                            ? "NULL"
                            : value.replace("|", "/")
                    );

                    if (i < columnCount) {
                        System.out.print(" | ");
                    }
                }

                System.out.println();
            }

        } catch (SQLException error) {

            printOracleError(error);
            System.exit(1);
        }
    }

    private static void runSystemReport(String adminIdText) {

        int adminId;

        try {
            adminId = Integer.parseInt(adminIdText);

            if (adminId <= 0) {
                throw new NumberFormatException();
            }

        } catch (NumberFormatException error) {

            System.err.println(
                "Invalid administrator user ID."
            );

            System.exit(1);
            return;
        }

        String username = "NANNY_WEBSITE";

        String password =
            System.getenv("NANNY_WEBSITE_DB_PASSWORD");

        if (password == null || password.isBlank()) {

            System.err.println(
                "Website database password is missing."
            );

            System.exit(1);
            return;
        }

        try (
            Connection connection =
                DriverManager.getConnection(
                    DB_URL, username, password
                )
        ) {

            // Enable DBMS_OUTPUT.
            try (
                CallableStatement enable =
                    connection.prepareCall(
                        "BEGIN DBMS_OUTPUT.ENABLE(NULL); END;"
                    )
            ) {
                enable.execute();
            }

            // Call the restricted PL/SQL wrapper.
            try (
                CallableStatement report =
                    connection.prepareCall(
                        "BEGIN " +
                        "NANNYCONNECT.WEBSITE_SYSTEM_REPORT(?); " +
                        "END;"
                    )
            ) {

                report.setInt(1, adminId);
                report.execute();
            }

            // Retrieve the PL/SQL DBMS_OUTPUT messages.
            String getLine =
                "BEGIN DBMS_OUTPUT.GET_LINE(?, ?); END;";

            try (
                CallableStatement output =
                    connection.prepareCall(getLine)
            ) {

                output.registerOutParameter(
                    1, Types.VARCHAR
                );

                output.registerOutParameter(
                    2, Types.INTEGER
                );

                while (true) {

                    output.execute();

                    String line =
                        output.getString(1);

                    int status =
                        output.getInt(2);

                    if (status != 0) {
                        break;
                    }

                    System.out.println(
                        line == null ? "" : line
                    );
                }
            }

        } catch (SQLException error) {

            printOracleError(error);
            System.exit(1);
        }
    }

    private static void printOracleError(
        SQLException error
    ) {

        System.err.println(
            "ORACLE_ERROR_CODE: " + error.getErrorCode()
        );

        System.err.println(
            "ORACLE_ERROR: " + error.getMessage()
        );
    }
}

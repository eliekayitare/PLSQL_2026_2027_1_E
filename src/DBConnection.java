
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.Statement;
import java.util.Scanner;

public class DBConnection {

    public static void main(String[] args) {

        Scanner input = new Scanner(System.in);

        System.out.print("Enter Oracle username: ");
        String username = input.nextLine();

        System.out.print("Enter Oracle password: ");
        String password = input.nextLine();

        String url = "jdbc:oracle:thin:@//localhost:1521/xe";

        try {
            Class.forName("oracle.jdbc.OracleDriver");

            Connection connection =
                DriverManager.getConnection(url, username, password);

            System.out.println("\nConnected to Oracle successfully!");

            Statement statement = connection.createStatement();

           ResultSet result = statement.executeQuery(
                       "SELECT COUNT(*) FROM SYSTEM.APP_USERS"
                );
           
    

            while (result.next()) {
                System.out.println(result.getString(1));
            }

            result.close();
            statement.close();
            connection.close();

        } catch (Exception e) {
            System.out.println("\nConnection failed!");
            System.out.println("Error: " + e.getMessage());
        }

        input.close();
    }
}

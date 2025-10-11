import java.io.BufferedReader;
import java.io.FileInputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.Paths;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.Statement;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;
import java.util.Properties;
import java.util.StringTokenizer;

public class DBClient {

    // Database configuration will be read from db.properties
    private static String dbType;
    private static String jdbcUrl;
    private static String dbUsername;
    private static String dbPassword;
    
    // Method to read properties from db.properties file
    private static Properties loadProperties() throws IOException {
        Properties props = new Properties();
        try (InputStream input = new FileInputStream("db.properties")) {
            props.load(input);
        }
        return props;
    }
    
    // Method to get database configuration based on database type
    private static void loadDatabaseConfig(String databaseType) throws IOException {
        Properties props = loadProperties();
        
        // Handle postgres -> postgresql mapping
        String propPrefix = databaseType;
        if ("postgres".equals(databaseType)) {
            propPrefix = "postgresql";
        }
        
        dbType = databaseType;
        jdbcUrl = props.getProperty(propPrefix + ".url");
        dbUsername = props.getProperty(propPrefix + ".username");
        dbPassword = props.getProperty(propPrefix + ".password");
        
        if (jdbcUrl == null || dbUsername == null || dbPassword == null) {
            throw new IllegalArgumentException("Database configuration not found for: " + databaseType);
        }
        
        System.out.println("Database Type: " + dbType);
        System.out.println("Database URL: " + jdbcUrl);
        System.out.println("Database Username: " + dbUsername);
    }
    
    public static void main(String[] args) {

        if (args.length < 2) {
            System.out.println("Usage: java DBClient <database-type> <path-to-sql-file>");
            System.out.println("Database types: mysql, postgres, mssql, oracle, db2");
            return;
        }

        String databaseType = args[0];
        String sqlFilePath = args[1];
        
        try {
            // Load database configuration from properties file
            loadDatabaseConfig(databaseType);
            
            try (Connection connection = DriverManager.getConnection(jdbcUrl, dbUsername, dbPassword)) {
                System.out.println("Connected to database.");
                runSQLScript(sqlFilePath, true, connection);
            }
        } catch (Exception e) {
            System.err.println("Error executing SQL script: " + e.getMessage());
            e.printStackTrace();
        }
    }

    public static void runSQLScript(String sqlScriptPath, boolean isPathProvided, Connection connection)
            throws SQLException {

        // check if the file exists
        Path path = Paths.get(sqlScriptPath);
        if(path != null && !Files.exists(path)) {
            System.err.println("SQL script file does not exist: " + sqlScriptPath);
            return;
        }
        PreparedStatement preparedStatement = null;
        Statement statement = null;
        try {
            connection.setAutoCommit(false);
            String dbScriptPath;
            if (isPathProvided) {
                dbScriptPath = sqlScriptPath;
            } else {
                dbScriptPath = sqlScriptPath + dbType + ".sql";
            }
            InputStream is = new FileInputStream(dbScriptPath);
            List<String> sqlStatements = readSQLStatements(is, dbType);
            for (String sqlStatement : sqlStatements) {
                if ("oracle".equals(dbType) || "db2".equals(dbType)) {
                    statement = connection.createStatement();
                    statement.executeUpdate(sqlStatement);
                } else {
                    preparedStatement = connection.prepareStatement(sqlStatement);
                    preparedStatement.execute();
                }
            }
            connection.commit();
        } catch (Exception e) {
            /* MigrationDBCreator extends from org.wso2.carbon.utils.dbcreator.DatabaseCreator and in the super class
            method getDatabaseType throws generic Exception */
            System.err.println("Error executing SQL script: " + e.getMessage());
            e.printStackTrace();
            if (connection != null) {
                connection.rollback();
            }
        } finally {
            if (statement != null) {
                statement.close();
            }
            if (preparedStatement != null) {
                preparedStatement.close();
            }
            if (connection != null) {
                connection.close();
            }
        }
        System.out.println("SQL script executed successfully.");
    }

    private static List<String> readSQLStatements(InputStream is, String dbType) {
        List<String> sqlStatements = new ArrayList<>();
        try {
            BufferedReader bufferedReader = new BufferedReader(new InputStreamReader(is, StandardCharsets.UTF_8));
            String sqlQuery = "";
            boolean isFoundQueryEnd = false;
            boolean isProcedure = false;

            String line;
            while ((line = bufferedReader.readLine()) != null) {
                line = line.trim();
                if (line.contains("Start of Procedure")) {
                    isProcedure = true;
                    continue;
                }
                if (line.contains("End of Procedure")) {
                    isProcedure = false;
                    isFoundQueryEnd = true;
                }
                if (line.startsWith("//") || line.startsWith("--")) {
                    continue;
                }
                StringTokenizer stringTokenizer = new StringTokenizer(line);
                if (stringTokenizer.hasMoreTokens()) {
                    String token = stringTokenizer.nextToken();
                    if ("REM".equalsIgnoreCase(token)) {
                        continue;
                    }
                }
                if (!isProcedure && line.contains("\\n")) {
                    line = line.replace("\\n", "");
                }

                if (!line.contains("End of Procedure")) {
                    sqlQuery += ' ' + line;
                }
                if (!isProcedure && line.contains(";")) {
                    isFoundQueryEnd = true;
                }
                if ("oracle".equals(dbType) || "db2".equals(dbType)) {
                    isFoundQueryEnd = "/".equals(line.trim());
                    sqlQuery = sqlQuery.replaceAll("/", "");
                }
                if (isFoundQueryEnd) {
                    if (sqlQuery.length() > 0) {
                        sqlStatements.add(sqlQuery.trim());
                    }
                    // Reset variables to read next SQL
                    sqlQuery = "";
                    isFoundQueryEnd = false;
                }
            }
            bufferedReader.close();
        } catch (IOException e) {
            System.err.println("Error reading SQL script: " + e.getMessage());
            e.printStackTrace();
        }
        return sqlStatements;
    }
}

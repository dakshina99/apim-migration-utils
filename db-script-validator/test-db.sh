#!/bin/bash

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

# Function to get JDBC URL for different database types
get_jdbc_url() {
  case "$1" in
    mysql)
      echo "https://repo1.maven.org/maven2/mysql/mysql-connector-java/8.0.30/mysql-connector-java-8.0.30.jar"
      ;;
    postgres)
      echo "https://repo1.maven.org/maven2/org/postgresql/postgresql/42.7.4/postgresql-42.7.4.jar"
      ;;
    mssql)
      echo "https://repo1.maven.org/maven2/com/microsoft/sqlserver/mssql-jdbc/12.10.0.jre11/mssql-jdbc-12.10.0.jre11.jar"
      ;;
    oracle)
      echo "https://repo1.maven.org/maven2/com/oracle/database/jdbc/ojdbc11/23.7.0.25.01/ojdbc11-23.7.0.25.01.jar"
      ;;
    db2)
      echo "https://repo1.maven.org/maven2/com/ibm/db2/jcc/11.5.9.0/jcc-11.5.9.0.jar"
      ;;
    *)
      print_error "Unknown DB type: $1"
      exit 1
      ;;
  esac
}

# Function to read property from db.properties file
get_property() {
    local db_type="$1"
    local property="$2"
    local props_file="db.properties"
    
    if [[ ! -f "$props_file" ]]; then
        print_error "Properties file not found: $props_file"
        return 1
    fi
    
    # Handle postgresql -> postgres mapping
    if [[ "$db_type" == "postgres" ]]; then
        db_type="postgresql"
    fi
    
    local key="${db_type}.${property}"
    local value=$(grep "^${key}=" "$props_file" | cut -d'=' -f2- | sed 's/^[[:space:]]*//' | sed 's/[[:space:]]*$//')
    
    if [[ -z "$value" ]]; then
        print_error "Property not found: $key in $props_file"
        return 1
    fi
    
    echo "$value"
}

# Function to get JDBC JAR filename (common naming)
get_jdbc_jar() {
    local db_type="$1"
    case "$db_type" in
        mysql)
            echo "drivers/mysql-driver.jar"
            ;;
        postgres)
            echo "drivers/postgres-driver.jar"
            ;;
        mssql)
            echo "drivers/mssql-driver.jar"
            ;;
        oracle)
            echo "drivers/oracle-driver.jar"
            ;;
        db2)
            echo "drivers/db2-driver.jar"
            ;;
        *)
            print_error "Unknown DB type: $db_type"
            exit 1
            ;;
    esac
}

# Function to download JDBC driver
download_jdbc_driver() {
    local db_type="$1"
    local jdbc_url=$(get_jdbc_url "$db_type")
    local jdbc_jar=$(get_jdbc_jar "$db_type")
    local original_jar_name=$(basename "$jdbc_url")
    
    # Create drivers directory if it doesn't exist
    if [[ ! -d "drivers" ]]; then
        print_info "Creating drivers directory..."
        mkdir -p drivers
    fi
    
    print_info "Checking for JDBC driver: $jdbc_jar"
    
    if [[ -f "$jdbc_jar" ]]; then
        print_success "JDBC driver for $db_type already exists: $jdbc_jar"
        return 0
    fi
    
    print_info "Downloading JDBC driver for $db_type..."
    print_info "URL: $jdbc_url"
    print_info "Will download to: $jdbc_jar"
    
    # Download with original name first, then rename and move to drivers directory
    if command -v curl >/dev/null 2>&1; then
        if curl -L -o "$original_jar_name" "$jdbc_url"; then
            mv "$original_jar_name" "$jdbc_jar"
            print_success "Downloaded and saved to: $jdbc_jar"
            return 0
        else
            print_error "Failed to download with curl"
            return 1
        fi
    elif command -v wget >/dev/null 2>&1; then
        if wget -O "$original_jar_name" "$jdbc_url"; then
            mv "$original_jar_name" "$jdbc_jar"
            print_success "Downloaded and saved to: $jdbc_jar"
            return 0
        else
            print_error "Failed to download with wget"
            return 1
        fi
    else
        print_error "Neither curl nor wget is available. Please install one of them."
        return 1
    fi
}

# Function to update DBClient.java with connection details from properties
update_dbclient_from_properties() {
    local db_type="$1"
    
    print_info "Reading database configuration from db.properties..."
    
    # Get connection details from properties file
    local db_url=$(get_property "$db_type" "url")
    local db_username=$(get_property "$db_type" "username")
    local db_password=$(get_property "$db_type" "password")
    local db_driver=$(get_property "$db_type" "driver")
    
    if [[ -z "$db_url" || -z "$db_username" || -z "$db_password" ]]; then
        print_error "Failed to read database configuration from properties file"
        return 1
    fi
    
    print_info "Database URL: $db_url"
    print_info "Database Username: $db_username"
    print_info "Database Driver: $db_driver"
    
    # Create backup of original DBClient.java
    if [[ ! -f "DBClient.java.backup" ]]; then
        cp DBClient.java DBClient.java.backup
        print_info "Created backup: DBClient.java.backup"
    fi
    
    # Update DBClient.java with new values
    print_info "Updating DBClient.java with database configuration..."
    
    # Handle postgresql -> postgres mapping for dbType variable
    local db_type_for_java="$db_type"
    if [[ "$db_type" == "postgres" ]]; then
        db_type_for_java="postgresql"
    fi
    
    sed -i.tmp "s|private static final String dbType = \".*\";|private static final String dbType = \"$db_type_for_java\";|" DBClient.java
    sed -i.tmp "s|private static final String JDBC_URL = \".*\";|private static final String JDBC_URL = \"$db_url\";|" DBClient.java
    sed -i.tmp "s|private static final String DB_USERNAME = \".*\";|private static final String DB_USERNAME = \"$db_username\";|" DBClient.java
    sed -i.tmp "s|private static final String DB_PASSWORD = \".*\";|private static final String DB_PASSWORD = \"$db_password\";|" DBClient.java
    
    # Remove temporary file created by sed
    rm -f DBClient.java.tmp
    
    print_success "DBClient.java updated with $db_type configuration"
    return 0
}

# Function to restore original DBClient.java
restore_dbclient() {
    if [[ -f "DBClient.java.backup" ]]; then
        mv DBClient.java.backup DBClient.java
        print_info "Restored original DBClient.java"
    fi
}

# Function to compile DBClient
compile_dbclient() {
    local db_type="$1"
    local jdbc_jar=$(get_jdbc_jar "$db_type")
    
    print_info "Compiling DBClient.java with $db_type JDBC driver..."
    
    if [[ ! -f "DBClient.java" ]]; then
        print_error "DBClient.java not found in current directory"
        return 1
    fi
    
    if [[ ! -f "$jdbc_jar" ]]; then
        print_error "JDBC driver not found: $jdbc_jar"
        return 1
    fi
    
    # Clean up any existing class files
    rm -f DBClient.class
    
    print_info "Running: javac -cp .:$jdbc_jar DBClient.java"
    
    if javac -cp ".:$jdbc_jar" DBClient.java; then
        print_success "Compilation successful - DBClient.class created"
        return 0
    else
        print_error "Compilation failed"
        return 1
    fi
}

# Function to run DBClient
run_dbclient() {
    local db_type="$1"
    local sql_file="$2"
    local jdbc_jar=$(get_jdbc_jar "$db_type")
    
    if [[ ! -f "$sql_file" ]]; then
        print_error "SQL file not found: $sql_file"
        return 1
    fi
    
    if [[ ! -f "DBClient.class" ]]; then
        print_error "DBClient.class not found. Compilation may have failed."
        return 1
    fi
    
    if [[ ! -f "$jdbc_jar" ]]; then
        print_error "JDBC driver not found: $jdbc_jar"
        return 1
    fi
    
    print_info "Running DBClient with $db_type database..."
    print_info "SQL file: $sql_file"
    print_info "JDBC driver: $jdbc_jar"
    print_info "Command: java -cp .:$jdbc_jar DBClient $db_type $sql_file"
    
    echo ""
    print_warning "Make sure your database is running and db.properties has correct connection details!"
    echo ""
    
    if java -cp ".:$jdbc_jar" DBClient "$db_type" "$sql_file"; then
        print_success "DBClient execution completed successfully"
        return 0
    else
        print_error "DBClient execution failed"
        print_warning "Check your database connection details in db.properties"
        return 1
    fi
}

# Function to get user input for database type
get_db_type() {
    echo ""
    print_info "SQL Script Tester for Multiple Database Types"
    print_info "============================================="
    echo ""
    
    echo "Supported database types (from db.properties):"
    echo "  1) mysql      - MySQL Database"
    echo "  2) postgres   - PostgreSQL Database"
    echo "  3) mssql      - Microsoft SQL Server"
    echo "  4) oracle     - Oracle Database"
    echo "  5) db2        - IBM DB2 Database"
    echo ""
    
    while true; do
        read -p "Enter database type (mysql/postgres/mssql/oracle/db2): " DB_TYPE
        
        case "$DB_TYPE" in
            mysql|postgres|mssql|oracle|db2)
                print_success "Selected database type: $DB_TYPE"
                break
                ;;
            1)
                DB_TYPE="mysql"
                print_success "Selected database type: $DB_TYPE"
                break
                ;;
            2)
                DB_TYPE="postgres"
                print_success "Selected database type: $DB_TYPE"
                break
                ;;
            3)
                DB_TYPE="mssql"
                print_success "Selected database type: $DB_TYPE"
                break
                ;;
            4)
                DB_TYPE="oracle"
                print_success "Selected database type: $DB_TYPE"
                break
                ;;
            5)
                DB_TYPE="db2"
                print_success "Selected database type: $DB_TYPE"
                break
                ;;
            *)
                print_error "Invalid database type. Please choose from: mysql, postgres, mssql, oracle, db2"
                ;;
        esac
    done
    
    echo ""
}

# Function to show usage
show_usage() {
    echo "Usage: $0 [sql-script-file]"
    echo ""
    echo "Arguments:"
    echo "  sql-script-file    SQL script file to execute (default: script.sql)"
    echo ""
    echo "Examples:"
    echo "  $0                 # Use default script.sql file"
    echo "  $0 my_script.sql   # Use custom SQL file"
    echo ""
    echo "The script will:"
    echo "  1. Ask you to select a database type"
    echo "  2. Download the appropriate JDBC driver"
    echo "  3. Compile DBClient.java with the JDBC driver"
    echo "  4. Run the SQL script using DBClient"
    echo "     (DBClient reads connection details from db.properties)"
    echo ""
    echo "Required files:"
    echo "  - DBClient.java (Java source file)"
    echo "  - db.properties (Database configuration)"
    echo "  - script.sql (or specified SQL file)"
}

# Main function
main() {
    # Check for help argument
    if [[ "$1" == "-h" || "$1" == "--help" ]]; then
        show_usage
        exit 0
    fi
    
    # Set SQL file (default to script.sql if not provided)
    local sql_file="${1:-script.sql}"
    
    print_info "SQL file to execute: $sql_file"
    
    # Check if SQL file exists
    if [[ ! -f "$sql_file" ]]; then
        print_error "SQL file not found: $sql_file"
        echo ""
        show_usage
        exit 1
    fi
    
    # Check if required files exist
    if [[ ! -f "DBClient.java" ]]; then
        print_error "DBClient.java not found in current directory"
        echo "Please make sure DBClient.java is in the same directory as this script."
        exit 1
    fi
    
    if [[ ! -f "db.properties" ]]; then
        print_error "db.properties not found in current directory"
        echo "Please make sure db.properties is in the same directory as this script."
        exit 1
    fi
    
    # Get database type from user
    get_db_type
    
    # Step 1: Download JDBC driver
    print_info "Step 1: Downloading JDBC driver for $DB_TYPE"
    if ! download_jdbc_driver "$DB_TYPE"; then
        print_error "Failed to download JDBC driver"
        exit 1
    fi
    
    echo ""
    
    # Step 2: Compile DBClient
    print_info "Step 2: Compiling DBClient.java"
    if ! compile_dbclient "$DB_TYPE"; then
        print_error "Failed to compile DBClient.java"
        exit 1
    fi
    
    echo ""
    
    # Step 3: Run DBClient
    print_info "Step 3: Executing SQL script"
    if ! run_dbclient "$DB_TYPE" "$sql_file"; then
        print_error "Failed to execute SQL script"
        exit 1
    fi
    
    echo ""
    print_success "All steps completed successfully!"
    print_info "JDBC driver: $(get_jdbc_jar "$DB_TYPE")"
    print_info "SQL file executed: $sql_file"
    print_info "Database type: $DB_TYPE"
}

# Check if script is being run directly
if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi

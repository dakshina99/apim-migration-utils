# WSO2 API Manager Migration Utilities

A collection of database utilities for WSO2 API Manager migration and maintenance tasks. This toolkit provides essential tools for validating SQL scripts and generating database schema differences across multiple database platforms.

## 📋 Overview

This repository contains two main utilities:

1. **DB Script Validator** - Test and validate SQL scripts against different database types
2. **Schema Diff Generator** - Generate schema differences between database instances using Liquibase

## 🚀 Features

- **Multi-Database Support**: MySQL, PostgreSQL, Microsoft SQL Server, Oracle, and IBM DB2
- **Automated JDBC Driver Management**: Automatically downloads required database drivers
- **Interactive Script Testing**: Easy-to-use scripts with guided prompts
- **Schema Comparison**: Generate SQL diff scripts between database instances
- **Docker Integration**: Uses Docker for Liquibase operations (schema diff generator)

## 📁 Project Structure

```
apim-migration-utils/
├── README.md
├── db-script-validator/          # SQL script validation tool
│   ├── DBClient.java            # Java client for database operations
│   ├── db.properties           # Database connection configurations
│   ├── script.sql              # Sample/test SQL script
│   └── test-db.sh              # Interactive script runner
└── schema-diff-generator/        # Database schema comparison tool
    ├── generate_db_diff.sh      # Schema diff generator script
    ├── liquibase-mysql.properties
    ├── liquibase-postgres.properties
    ├── liquibase-mssql.properties
    └── liquibase-oracle.properties
```

## 🛠️ Prerequisites

### General Requirements
- **Java 8 or higher** (for DB Script Validator)
- **Docker** (for Schema Diff Generator)
- **curl** or **wget** (for downloading JDBC drivers)

### Database Requirements
- Access to target database instances
- Appropriate database credentials
- Network connectivity to database servers

## 📖 Usage Guide

### 1. DB Script Validator

Test SQL scripts against different database types with automatic JDBC driver management.

#### Quick Start

1. **Navigate to the db-script-validator directory:**
   ```bash
   cd db-script-validator
   ```

2. **Configure database connections:**
   Edit `db.properties` with your database connection details:
   ```properties
   # Example for MySQL
   mysql.url=jdbc:mysql://localhost:3306/your_database
   mysql.username=your_username
   mysql.password=your_password
   
   # Example for PostgreSQL  
   postgresql.url=jdbc:postgresql://localhost:5432/your_database
   postgresql.username=your_username
   postgresql.password=your_password
   ```

3. **Run the interactive script:**
   ```bash
   ./test-db.sh
   ```
   
   Or specify a custom SQL file:
   ```bash
   ./test-db.sh my_custom_script.sql
   ```

#### What the script does:
- ✅ Prompts you to select database type (mysql/postgres/mssql/oracle/db2)
- ✅ Downloads appropriate JDBC driver automatically
- ✅ Compiles Java client with database-specific driver
- ✅ Executes your SQL script against the selected database
- ✅ Provides colored output for easy error identification

#### Supported Database Types:
- **MySQL** - `mysql`
- **PostgreSQL** - `postgres`
- **Microsoft SQL Server** - `mssql`
- **Oracle Database** - `oracle`
- **IBM DB2** - `db2`

### 2. Schema Diff Generator

Generate schema differences between database instances using Liquibase.

#### Quick Start

1. **Navigate to the schema-diff-generator directory:**
   ```bash
   cd schema-diff-generator
   ```

2. **Configure database connections:**
   Edit the appropriate properties file for your database type:
   - `liquibase-mysql.properties`
   - `liquibase-postgres.properties`
   - `liquibase-mssql.properties`
   - `liquibase-oracle.properties`

   Example configuration:
   ```properties
   # Live database (current state)
   url=jdbc:mysql://localhost:3306/live_db
   username=db_user
   password=db_password
   
   # Reference database (target state)
   referenceUrl=jdbc:mysql://localhost:3306/reference_db
   referenceUsername=db_user
   referencePassword=db_password
   ```

3. **Run the schema diff generator:**
   ```bash
   ./generate_db_diff.sh
   ```

#### What the script does:
- ✅ Prompts you to select database type
- ✅ Downloads appropriate JDBC driver
- ✅ Uses Docker to run Liquibase diff operations
- ✅ Generates XML changelog file
- ✅ Creates clean SQL diff file
- ✅ Removes Liquibase metadata for cleaner output

#### Output Files:
- `db-diff-{database-type}.sql` - Clean SQL diff script
- `changelog/sync_live_db.xml` - Liquibase changelog file

## 🔧 Configuration

### Database Connection Properties

Each database type requires specific connection parameters in the properties files:

#### MySQL
```properties
mysql.url=jdbc:mysql://localhost:3306/database_name?useSSL=false&serverTimezone=UTC
mysql.username=username
mysql.password=password
mysql.driver=com.mysql.cj.jdbc.Driver
```

#### PostgreSQL
```properties
postgresql.url=jdbc:postgresql://localhost:5432/database_name
postgresql.username=username
postgresql.password=password
postgresql.driver=org.postgresql.Driver
```

#### Microsoft SQL Server
```properties
mssql.url=jdbc:sqlserver://localhost:1433;databaseName=database_name;encrypt=false
mssql.username=username
mssql.password=password
mssql.driver=com.microsoft.sqlserver.jdbc.SQLServerDriver
```

#### Oracle
```properties
oracle.url=jdbc:oracle:thin:@localhost:1521/XE
oracle.username=username
oracle.password=password
oracle.driver=oracle.jdbc.driver.OracleDriver
```

#### IBM DB2
```properties
db2.url=jdbc:db2://localhost:50000/database_name
db2.username=username
db2.password=password
db2.driver=com.ibm.db2.jcc.DB2Driver
```

## 🐛 Troubleshooting

### Common Issues

1. **"JDBC driver not found"**
   - Ensure internet connectivity for automatic driver download
   - Check if `drivers/` directory has proper permissions

2. **"Database connection failed"**
   - Verify database server is running
   - Check connection parameters in properties files
   - Ensure network connectivity to database server

3. **"Compilation failed"**
   - Verify Java is installed and accessible
   - Check if JDBC driver was downloaded successfully

4. **Docker issues (Schema Diff Generator)**
   - Ensure Docker is installed and running
   - Check Docker permissions for volume mounting

### Getting Help

If you encounter issues:

1. Check the colored output for specific error messages
2. Verify database connectivity using your preferred database client
3. Ensure all prerequisites are installed and accessible
4. Review the properties files for correct connection parameters

## 📝 Examples

### Testing a Migration Script
```bash
cd db-script-validator
# Edit your migration script
vim script.sql

# Run against MySQL
./test-db.sh
# Select: mysql
```

### Generating Schema Differences
```bash
cd schema-diff-generator
# Configure your database connections
vim liquibase-mysql.properties

# Generate differences
./generate_db_diff.sh
# Select: mysql

# Review the generated diff
cat db-diff-mysql.sql
```

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test with different database types
5. Submit a pull request

---

**Note**: Always test scripts in a development environment before running in production. Ensure you have proper database backups before executing any migration scripts.
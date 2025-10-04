#!/usr/bin/env bash
set -euo pipefail

# ===========================================
# 0️⃣  Config
# ===========================================

echo "🔧 WSO2 APIM Database Schema Diff Generator"
echo "==========================================="
echo ""
echo "📋 Supported Database Types:"
echo "   1. mysql    - MySQL Database"
echo "   2. postgres - PostgreSQL Database" 
echo "   3. mssql    - Microsoft SQL Server"
echo "   4. oracle   - Oracle Database"
echo "   5. db2      - IBM DB2"
echo ""

# Get database type from user input
while true; do
  read -p "🔍 Select database type (mysql/postgres/mssql/oracle/db2): " DB_TYPE
  case "$DB_TYPE" in
    mysql|postgres|mssql|oracle|db2)
      echo "✅ Selected database type: $DB_TYPE"
      break
      ;;
    *)
      echo "❌ Invalid database type. Please choose from: mysql, postgres, mssql, oracle, db2"
      ;;
  esac
done

PROP_FILE="liquibase-${DB_TYPE}.properties"
CHANGELOG_FILE="sync_live_db.xml"
DIFF_SQL_FILE="db-diff-${DB_TYPE}.sql"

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
      echo "https://repo1.maven.org/maven2/com/ibm/db2/jcc/db2jcc4/11.5.9.0/db2jcc4-11.5.9.0.jar"
      ;;
    *)
      echo "❌ Unknown DB type: $1" >&2
      exit 1
      ;;
  esac
}

# ===========================================
# 1️⃣  Update liquibase properties with selected DB type
# ===========================================
echo ""
echo "📝 Using configuration file: $PROP_FILE"

# Check if the database-specific properties file exists
if [[ ! -f "$PROP_FILE" ]]; then
  echo "❌ Properties file not found: $PROP_FILE"
  echo "   Please ensure the database-specific properties file exists"
  exit 1
fi

get_prop() {
  grep -E "^$1=" "$PROP_FILE" | cut -d'=' -f2-
}

# Read properties from database-specific file
LIVE_URL=$(get_prop "url")
LIVE_USER=$(get_prop "username")
LIVE_PASS=$(get_prop "password")
REF_URL=$(get_prop "referenceUrl")
REF_USER=$(get_prop "referenceUsername")
REF_PASS=$(get_prop "referencePassword")

echo "✅ Configuration loaded from $PROP_FILE"

# ===========================================
# 2️⃣  Prepare JDBC driver for $DB_TYPE
# ===========================================
echo ""
echo "📦 Setting up JDBC driver for $DB_TYPE..."

JDBC_URL=$(get_jdbc_url "$DB_TYPE")
mkdir -p drivers
DRIVER_FILE="drivers/${DB_TYPE}-driver.jar"

if [[ ! -f "$DRIVER_FILE" ]]; then
  echo "⬇️  Downloading JDBC driver for $DB_TYPE..."
  echo "   Source: $JDBC_URL"
  curl -L "${JDBC_URL}" -o "$DRIVER_FILE"
  echo "✅ JDBC driver downloaded successfully"
else
  echo "✅ JDBC driver already exists for $DB_TYPE"
fi

# Prepare changelog directory
echo "📁 Preparing changelog directory..."
rm -rf changelog
mkdir -p changelog

# ===========================================
# 3️⃣  Run Liquibase inside Docker
# ===========================================
echo ""
echo "🚀 Running Liquibase diff for $DB_TYPE..."
echo "   Properties file: $PROP_FILE"
echo "   Output file: $DIFF_SQL_FILE"

docker run --rm \
  -v "$(pwd)/$PROP_FILE":/liquibase/liquibase.properties \
  -v "$(pwd)/drivers":/liquibase/drivers \
  -v "$(pwd)/changelog":/liquibase/changelog \
  liquibase/liquibase:latest \
  --classpath=/liquibase/$DRIVER_FILE \
  --defaults-file=/liquibase/liquibase.properties \
  diffChangeLog \
  --changeLogFile=/liquibase/changelog/$CHANGELOG_FILE

echo "📝 Generating SQL diff..."
docker run --rm \
  -v "$(pwd)/$PROP_FILE":/liquibase/liquibase.properties \
  -v "$(pwd)/drivers":/liquibase/drivers \
  -v "$(pwd)/changelog":/liquibase/changelog \
  liquibase/liquibase:latest \
  --classpath=/liquibase/$DRIVER_FILE \
  --defaults-file=/liquibase/liquibase.properties \
  updateSQL \
  --changeLogFile=$CHANGELOG_FILE \
  > "$DIFF_SQL_FILE"

# ===========================================
# 4️⃣  Clean up the generated SQL
# ===========================================
echo "🧹 Cleaning up generated SQL..."

# Remove lines containing DATABASECHANGELOG (case-insensitive)
sed -i '' '/[Dd][Aa][Tt][Aa][Bb][Aa][Ss][Ee][Cc][Hh][Aa][Nn][Gg][Ee][Ll][Oo][Gg]/d' "$DIFF_SQL_FILE"
# Remove lines containing comments
sed -i '' '/--/d' "$DIFF_SQL_FILE"
# Remove empty lines
sed -i '' '/^$/d' "$DIFF_SQL_FILE"
# Add 1 line break after each line
sed -i '' 'G' "$DIFF_SQL_FILE"
# Remove GO statements (specific to MSSQL)
sed -i '' '/^GO$/d' "$DIFF_SQL_FILE"
# Remove multiple consecutive empty lines
sed -i '' '/^$/N;/^\n$/d' "$DIFF_SQL_FILE"

echo ""
echo "🎉 Database diff generation complete!"
echo "=================================="
echo "📊 Results:"
echo "   • Database Type: $DB_TYPE"
echo "   • Properties File: $PROP_FILE"
echo "   • Output File: $DIFF_SQL_FILE"
echo "   • Changelog: changelog/$CHANGELOG_FILE"
echo ""
echo "✅ Check $DIFF_SQL_FILE for the database schema differences!"

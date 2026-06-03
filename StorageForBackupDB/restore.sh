#!/bin/bash
# =============================================================================
# RESTORE — run this on the DB VM (ssh ivansto@<db_public_ip>)
#
# What it does:
#   1. Stops the Flask app on the app VM (so it disconnects from the DB)
#   2. Drops and recreates the quiz database (clears the empty schema
#      that was created during VM setup — required to avoid table conflicts)
#   3. Downloads the chosen backup from blob storage
#   4. Restores the dump into the fresh database
#   5. Starts the Flask app back up
#
# Prerequisites on the DB VM:
#   - Azure CLI installed:
#       curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
#   - .pgpass set so psql does not prompt for a password:
#       echo "localhost:5432:quiz:quizadmin:<DB_PASSWORD>" > ~/.pgpass
#       chmod 600 ~/.pgpass
#
# Set these three variables before running:
# =============================================================================

STORAGE_ACCOUNT="quizdbbackupivansto"
STORAGE_KEY="<YOUR_STORAGE_KEY>"
CONTAINER="db-backups"
BACKUP_FILE="<BACKUP_FILE_NAME>"   # e.g. quiz_backup_20260603_084210.sql
APP_VM_IP="<APP_VM_PUBLIC_IP>"     # needed to stop/start the Flask service

# -- List available backups (uncomment to check before restoring) -------------
# az storage blob list \
#     --account-name "$STORAGE_ACCOUNT" \
#     --account-key "$STORAGE_KEY" \
#     --container-name "$CONTAINER" \
#     --query "[].name" -o table

# -- Stop the app so it releases the DB connection ----------------------------
echo "==> Stopping quiz-app on app VM ($APP_VM_IP)..."
ssh ivansto@$APP_VM_IP 'sudo systemctl stop quiz-app'

# -- Drop and recreate a clean database ---------------------------------------
# This removes the empty schema created during VM boot so the restore
# does not hit "table already exists" errors.
echo "==> Recreating clean quiz database..."
sudo -u postgres psql <<'SQL'
DROP DATABASE IF EXISTS quiz;
CREATE DATABASE quiz OWNER quizadmin ENCODING 'UTF8' TEMPLATE template0 LC_COLLATE 'C.UTF-8' LC_CTYPE 'C.UTF-8';
SQL

sudo -u postgres psql -d quiz <<'SQL'
GRANT ALL ON SCHEMA public TO quizadmin;
ALTER SCHEMA public OWNER TO quizadmin;
SQL

# -- Download backup from blob ------------------------------------------------
echo "==> Downloading $BACKUP_FILE from blob storage..."
az storage blob download \
    --account-name "$STORAGE_ACCOUNT" \
    --account-key "$STORAGE_KEY" \
    --container-name "$CONTAINER" \
    --name "$BACKUP_FILE" \
    --file /tmp/restore.sql

# -- Restore ------------------------------------------------------------------
echo "==> Restoring database..."
psql -U quizadmin -h localhost quiz < /tmp/restore.sql

# -- Cleanup ------------------------------------------------------------------
rm -f /tmp/restore.sql

# -- Start the app back up ----------------------------------------------------
echo "==> Starting quiz-app on app VM ($APP_VM_IP)..."
ssh ivansto@$APP_VM_IP 'sudo systemctl start quiz-app'

echo ""
echo "Restore complete. App is back up at https://aztest.dnsabr.com"

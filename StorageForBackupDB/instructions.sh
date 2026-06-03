# =============================================================================
# QUIZ APP — DB BACKUP AND RESTORE INSTRUCTIONS
# Run these commands manually, one by one.
# Storage account : quizdbbackupivansto
# Container       : db-backups
# Storage key     : <YOUR_STORAGE_KEY>
# =============================================================================


# =============================================================================
# PART 1 — BACKUP
# Run all of this on the DB VM:  ssh ivansto@<db_public_ip>
# =============================================================================


# Install Azure CLI (only needed once — skip if already installed)
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash


# Set up .pgpass so pg_dump does not ask for a password.
# Replace <DB_PASSWORD> with the value from Key Vault secret quiz-db-password.
echo "localhost:5432:quiz:quizadmin:<DB_PASSWORD>" > ~/.pgpass
chmod 600 ~/.pgpass


# Dump the entire database to a file. The filename includes the current
# date and time so each backup is unique and you can keep multiple versions.
pg_dump -U quizadmin -h localhost quiz > /tmp/quiz_backup_$(date +%Y%m%d_%H%M%S).sql


# Check the file was created and see its size
ls -lh /tmp/quiz_backup_*.sql


# Upload the dump to Azure Blob Storage.
# Replace <BACKUP_FILE_NAME> with the actual filename from the step above
# (e.g. quiz_backup_20260603_084210.sql).
az storage blob upload \
    --account-name quizdbbackupivansto \
    --account-key "<YOUR_STORAGE_KEY>" \
    --container-name db-backups \
    --name <BACKUP_FILE_NAME> \
    --file /tmp/<BACKUP_FILE_NAME>


# Confirm the file is in the blob container
az storage blob list \
    --account-name quizdbbackupivansto \
    --account-key "<YOUR_STORAGE_KEY>" \
    --container-name db-backups \
    --query "[].name" -o table


# You can now destroy the VMs. The backup is safe in blob storage.
# terraform destroy


# =============================================================================
# PART 2 — RESTORE
# Do this after a fresh terraform apply, once both VMs are up.
# The app setup creates an empty schema on boot — we need to wipe it
# before restoring, otherwise you will get "table already exists" errors.
# =============================================================================


# --- On the APP VM first (ssh ivansto@<app_public_ip>) ---

# Stop the Flask app so it releases its connection to the database
sudo systemctl stop quiz-app


# --- Now switch to the DB VM (ssh ivansto@<db_public_ip>) ---

# Install Azure CLI (only needed once — skip if already installed)
curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash


# Set up .pgpass again on the new DB VM
echo "localhost:5432:quiz:quizadmin:<DB_PASSWORD>" > ~/.pgpass
chmod 600 ~/.pgpass


# Drop the existing quiz database (the empty one created during VM setup)
sudo -u postgres psql -c "DROP DATABASE IF EXISTS quiz;"


# Recreate it clean, owned by quizadmin
sudo -u postgres psql -c "CREATE DATABASE quiz OWNER quizadmin ENCODING 'UTF8' TEMPLATE template0 LC_COLLATE 'C.UTF-8' LC_CTYPE 'C.UTF-8';"


# Grant quizadmin full access to the public schema
sudo -u postgres psql -d quiz -c "GRANT ALL ON SCHEMA public TO quizadmin; ALTER SCHEMA public OWNER TO quizadmin;"


# Download the backup from blob storage.
# Replace <BACKUP_FILE_NAME> with the file you want to restore
# (run the blob list command from Part 1 to see all available backups).
az storage blob download \
    --account-name quizdbbackupivansto \
    --account-key "<YOUR_STORAGE_KEY>" \
    --container-name db-backups \
    --name <BACKUP_FILE_NAME> \
    --file /tmp/restore.sql


# Restore the dump into the clean database
psql -U quizadmin -h localhost quiz < /tmp/restore.sql


# Clean up the local restore file
rm /tmp/restore.sql


# --- Back on the APP VM (ssh ivansto@<app_public_ip>) ---

# Start the Flask app — it will connect to the restored database
sudo systemctl start quiz-app


# Verify the app is running
sudo systemctl status quiz-app

#!/bin/bash
# =============================================================================
# BACKUP — run this on the DB VM (ssh ivansto@<db_public_ip>)
#
# What it does:
#   1. Dumps the entire quiz database (users, questions, test history, scores)
#   2. Uploads the dump to Azure Blob Storage
#
# Prerequisites on the DB VM:
#   - Azure CLI installed:
#       curl -sL https://aka.ms/InstallAzureCLIDeb | sudo bash
#   - .pgpass set so pg_dump does not prompt for a password:
#       echo "localhost:5432:quiz:quizadmin:<DB_PASSWORD>" > ~/.pgpass
#       chmod 600 ~/.pgpass
# =============================================================================

STORAGE_ACCOUNT="quizdbbackupivansto"
STORAGE_KEY="<YOUR_STORAGE_KEY>"
CONTAINER="db-backups"

# -- Dump the database --------------------------------------------------------
BACKUP_FILE="quiz_backup_$(date +%Y%m%d_%H%M%S).sql"
echo "==> Dumping database to /tmp/$BACKUP_FILE ..."
pg_dump -U quizadmin -h localhost quiz > /tmp/$BACKUP_FILE
echo "    Done. File size: $(du -sh /tmp/$BACKUP_FILE | cut -f1)"

# -- Upload to blob -----------------------------------------------------------
echo "==> Uploading to blob storage..."
az storage blob upload \
    --account-name "$STORAGE_ACCOUNT" \
    --account-key "$STORAGE_KEY" \
    --container-name "$CONTAINER" \
    --name "$BACKUP_FILE" \
    --file "/tmp/$BACKUP_FILE"

# -- Cleanup local temp file --------------------------------------------------
rm -f "/tmp/$BACKUP_FILE"

echo ""
echo "Backup complete: $BACKUP_FILE"
echo ""
echo "List all backups:"
echo "  az storage blob list \\"
echo "      --account-name $STORAGE_ACCOUNT \\"
echo "      --account-key \"$STORAGE_KEY\" \\"
echo "      --container-name $CONTAINER \\"
echo "      --query \"[].name\" -o table"

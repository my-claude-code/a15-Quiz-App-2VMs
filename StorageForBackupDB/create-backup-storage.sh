#!/bin/bash
set -euo pipefail

RG="StorageForBackupDB"
STORAGE_ACCOUNT="quizdbbackupivansto"
CONTAINER="db-backups"
LOCATION="West Europe"

echo "==> Creating resource group $RG..."
az group create --name "$RG" --location "$LOCATION" --output none

echo "==> Creating storage account $STORAGE_ACCOUNT..."
az storage account create \
    --name "$STORAGE_ACCOUNT" \
    --resource-group "$RG" \
    --location "$LOCATION" \
    --sku Standard_LRS \
    --kind StorageV2 \
    --access-tier Hot \
    --output none

echo "==> Fetching storage account key..."
STORAGE_KEY=$(az storage account keys list \
    --account-name "$STORAGE_ACCOUNT" \
    --resource-group "$RG" \
    --query "[0].value" -o tsv)

echo "==> Creating blob container $CONTAINER..."
az storage container create \
    --name "$CONTAINER" \
    --account-name "$STORAGE_ACCOUNT" \
    --account-key "$STORAGE_KEY" \
    --output none

echo ""
echo "============================================================"
echo " Storage account : $STORAGE_ACCOUNT"
echo " Container       : $CONTAINER"
echo " Resource group  : $RG"
echo " Location        : $LOCATION"
echo "============================================================"
echo " Storage key:"
echo " $STORAGE_KEY"
echo "============================================================"
echo ""
echo "--- BACKUP (run on DB VM) ---"
echo ""
echo "BACKUP_FILE=quiz_backup_\$(date +%Y%m%d_%H%M%S).sql"
echo "pg_dump -U quizadmin -h localhost quiz > /tmp/\$BACKUP_FILE"
echo "az storage blob upload \\"
echo "    --account-name $STORAGE_ACCOUNT \\"
echo "    --account-key \"$STORAGE_KEY\" \\"
echo "    --container-name $CONTAINER \\"
echo "    --name \$BACKUP_FILE \\"
echo "    --file /tmp/\$BACKUP_FILE"
echo ""
echo "--- RESTORE (run on DB VM after fresh deploy) ---"
echo ""
echo "# List available backups:"
echo "az storage blob list \\"
echo "    --account-name $STORAGE_ACCOUNT \\"
echo "    --account-key \"$STORAGE_KEY\" \\"
echo "    --container-name $CONTAINER \\"
echo "    --query \"[].name\" -o table"
echo ""
echo "# Download and restore:"
echo "az storage blob download \\"
echo "    --account-name $STORAGE_ACCOUNT \\"
echo "    --account-key \"$STORAGE_KEY\" \\"
echo "    --container-name $CONTAINER \\"
echo "    --name <BACKUP_FILE_NAME> \\"
echo "    --file /tmp/restore.sql"
echo "psql -U quizadmin -h localhost quiz < /tmp/restore.sql"

#!/bin/bash
#
# Script  : refresh-db-secret.sh
# Purpose : Copy the database password from Azure Key Vault into k3s.
# Usage   : sudo bash refresh-db-secret.sh

# Stop the script if any command fails
set -e

# ---------- Variables ----------
VAULT_NAME="kv-shackpulse-01"
VAULT_SECRET="postgres-password"
NAMESPACE="shackpulse"
K8S_SECRET="postgres-secret"

# ---------- Step 1: Log in to Azure ----------
echo "Logging in to Azure..."
az login --identity --output none

# ---------- Step 2: Read the password from Key Vault ----------
echo "Reading the password from $VAULT_NAME..."
DB_PASSWORD=$(az keyvault secret show --vault-name "$VAULT_NAME" --name "$VAULT_SECRET" --query value -o tsv)

# Check that the password is not empty
if [ -z "$DB_PASSWORD" ]; then
    echo "ERROR: Could not read the password"
    exit 1
fi

# ---------- Step 3: Delete the old Kubernetes secret ----------
echo "Deleting the old secret..."
k3s kubectl delete secret "$K8S_SECRET" -n "$NAMESPACE" --ignore-not-found

# ---------- Step 4: Create the new Kubernetes secret ----------
echo "Creating the new secret..."
k3s kubectl create secret generic "$K8S_SECRET" -n "$NAMESPACE" \
    --from-literal=POSTGRES_PASSWORD="$DB_PASSWORD"

echo "Done. The password is now in k3s."

#!/bin/bash
# Copies the passwords from Azure Key Vault into k3s.
# Run with: sudo bash copy-secrets.sh

# Stop if any command fails
set -e

VAULT_NAME="kv-shackpulse-01"
NAMESPACE="shackpulse"

echo "Logging in to Azure..."
az login --identity --output none

echo "Reading passwords from Key Vault..."
DB_PASSWORD=$(az keyvault secret show --vault-name $VAULT_NAME --name postgres-password --query value -o tsv)
JWT_SECRET=$(az keyvault secret show --vault-name $VAULT_NAME --name jwt-secret --query value -o tsv)
ADMIN_PASSWORD=$(az keyvault secret show --vault-name $VAULT_NAME --name admin-password --query value -o tsv)

echo "Creating the database secret..."
k3s kubectl -n $NAMESPACE delete secret postgres-secret --ignore-not-found
k3s kubectl -n $NAMESPACE create secret generic postgres-secret \
    --from-literal=POSTGRES_PASSWORD="$DB_PASSWORD"

echo "Creating the backend secret..."
k3s kubectl -n $NAMESPACE delete secret backend-secret --ignore-not-found
k3s kubectl -n $NAMESPACE create secret generic backend-secret \
    --from-literal=JWT_SECRET="$JWT_SECRET" \
    --from-literal=SEED_ADMIN_PASSWORD="$ADMIN_PASSWORD"

echo "Done."

#!/bin/bash
#
# Script  : refresh-acr-secret.sh
# Purpose : Get a new ACR token and save it in k3s,
#           so that k3s can pull images from ACR.
# Usage   : sudo bash refresh-acr-secret.sh

# Stop the script if any command fails
set -e

# ---------- Variables ----------
ACR_NAME="shubhamacr01"
ACR_SERVER="$ACR_NAME.azurecr.io"
ACR_USER="00000000-0000-0000-0000-000000000000"
NAMESPACE="shackpulse"
SECRET_NAME="acr-pull"

# ---------- Step 1: Log in to Azure ----------
echo "Logging in to Azure..."
az login --identity --output none

# ---------- Step 2: Get a token ----------
echo "Getting a token from $ACR_NAME..."
TOKEN=$(az acr login --name "$ACR_NAME" --expose-token --query accessToken -o tsv)

# Check that the token is not empty
if [ -z "$TOKEN" ]; then
    echo "ERROR: Could not get the token"
    exit 1
fi

# ---------- Step 3: Delete the old secret ----------
echo "Deleting the old secret..."
k3s kubectl delete secret "$SECRET_NAME" -n "$NAMESPACE" --ignore-not-found

# ---------- Step 4: Create the new secret ----------
echo "Creating the new secret..."
k3s kubectl create secret docker-registry "$SECRET_NAME" -n "$NAMESPACE" \
    --docker-server="$ACR_SERVER" \
    --docker-username="$ACR_USER" \
    --docker-password="$TOKEN"

# ---------- Step 5: Tell pods to use the secret ----------
echo "Updating the service account..."
k3s kubectl patch serviceaccount default -n "$NAMESPACE" \
    -p "{\"imagePullSecrets\":[{\"name\":\"$SECRET_NAME\"}]}"

echo "Done. k3s can now pull images from $ACR_NAME."

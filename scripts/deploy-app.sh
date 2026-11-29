#!/bin/bash
# Updates the app on k3s to a new image version.
# GitHub Actions runs this on vm-k3s using Azure Run Command.
# Usage: deploy-app.sh <image tag>

# Stop if any command fails
set -e

TAG="$1"
ACR_SERVER="shubhamacr01.azurecr.io"
NAMESPACE="shackpulse"
KUBECTL="/usr/local/bin/k3s kubectl -n $NAMESPACE"

if [ -z "$TAG" ]; then
    echo "ERROR: no image tag given"
    exit 1
fi

echo "Getting a fresh ACR token..."
systemctl start acr-refresh.service

echo "Updating the images to $TAG..."
$KUBECTL set image deployment/backend backend=$ACR_SERVER/shackpulse-api:$TAG
$KUBECTL set image deployment/frontend frontend=$ACR_SERVER/shackpulse-web:$TAG

echo "Waiting for the new pods..."
$KUBECTL rollout status deployment/backend --timeout=240s
$KUBECTL rollout status deployment/frontend --timeout=240s

# The pipeline looks for this word to know the deployment worked
echo "DEPLOY_SUCCESS"

#!/usr/bin/env bash
set -euo pipefail

IMAGE_TAG="$1"

if [ -z "${IMAGE_TAG}" ]; then
  echo "Usage: kubectl_staging_deploy.sh <image-tag>"
  exit 1
fi

NAMESPACE="staging"

# Apply manifests (you can template image via env or kustomize; keeping simple)
kubectl apply -n ${NAMESPACE} -f manifests/app-staging/app-staging-deployment.yaml
kubectl apply -n ${NAMESPACE} -f manifests/app-staging/app-staging-service.yaml

kubectl set image deployment/ci-cd-app-staging \
  app=your-registry.io/your-namespace/jenkins-k8s-ci-cd-app:${IMAGE_TAG} \
  -n ${NAMESPACE}

kubectl rollout status deployment/ci-cd-app-staging -n ${NAMESPACE}
#!/usr/bin/env bash
set -euo pipefail

NAMESPACE="production"
SERVICE_NAME="ci-cd-app-prod"

ACTIVE_ENV=$(kubectl get svc ${SERVICE_NAME} -n ${NAMESPACE} -o jsonpath='{.spec.selector.color}')
if [ "${ACTIVE_ENV}" == "blue" ]; then
  TARGET_ENV="green"
else
  TARGET_ENV="blue"
fi

echo "Active color: ${ACTIVE_ENV}, target color: ${TARGET_ENV}"

kubectl apply -n ${NAMESPACE} -f manifests/app-production/app-prod-${TARGET_ENV}-deployment.yaml

kubectl rollout status deployment/ci-cd-app-${TARGET_ENV} -n ${NAMESPACE}

kubectl patch svc ${SERVICE_NAME} -n ${NAMESPACE} \
  -p "{\"spec\":{\"selector\":{\"app\":\"ci-cd-app\",\"color\":\"${TARGET_ENV}\"}}}"

echo "Switched production traffic to ${TARGET_ENV}"
#!/usr/bin/env bash
set -euo pipefail

TRIVY_VERSION="0.51.2"  # adjust as needed

wget -qO- https://github.com/aquasecurity/trivy/releases/download/v${TRIVY_VERSION}/trivy_${TRIVY_VERSION}_Linux-64bit.tar.gz \
  | tar zxvf - -C /usr/local/bin

trivy --version
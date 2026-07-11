# Jenkins on Kubernetes CI/CD Pipeline

This repository implements an enterprise-grade CI/CD pipeline using Jenkins running on a Kubernetes cluster. It demonstrates dynamic Kubernetes build agents, automated quality and security gates with SonarQube and Trivy, and zero-downtime blue-green deployments to a production environment. [file:1]

## Architecture Overview

The pipeline is event-driven, starting from a developer `git push` to the application repository and ending with a blue-green traffic switch in the production Kubernetes namespace. The core components are: [file:1]

- **Jenkins Master**: Stateful orchestrator running as a Kubernetes StatefulSet in the `jenkins` namespace, backed by a PersistentVolumeClaim. It stores jobs, pipeline definitions, and credentials.
- **Dynamic Jenkins Agents**: Ephemeral Pods spawned via the Jenkins Kubernetes plugin. Each pipeline run provisions a Pod with multiple containers (build/test tools, image builder, kubectl) and destroys it after completion.
- **SonarQube**: Performs Static Application Security Testing (SAST) and code quality analysis on the application source code. A quality gate is enforced via the Jenkins pipeline.
- **Trivy**: Scans the built container image for vulnerabilities (CVEs) and fails the pipeline on CRITICAL issues.
- **Container Image Registry**: External registry (e.g., Docker Hub, ECR) where versioned application images are pushed.
- **Kubernetes Application Cluster**: Namespaces `staging` and `production` host the application Deployments and Services, including blue-green Deployments in production.

Refer to `ARCHITECTURE.png` for the detailed CI/CD flow diagram.

## Repository Structure

```text
jenkins-on-kubernetes-ci-cd/
├─ README.md
├─ ARCHITECTURE.png
├─ Jenkinsfile
├─ .gitignore
│
├─ app/
│  ├─ Dockerfile
│  ├─ package.json
│  ├─ src/
│  │  └─ index.js
│  ├─ tests/
│  │  └─ sample.test.js
│  └─ sonar-project.properties
│
├─ manifests/
│  ├─ namespaces/
│  │  ├─ jenkins-namespace.yaml
│  │  ├─ staging-namespace.yaml
│  │  └─ production-namespace.yaml
│  │
│  ├─ rbac/
│  │  ├─ jenkins-serviceaccount.yaml
│  │  ├─ jenkins-role.yaml
│  │  ├─ jenkins-rolebinding.yaml
│  │  ├─ jenkins-clusterrole.yaml
│  │  └─ jenkins-clusterrolebinding.yaml
│  │
│  ├─ jenkins/
│  │  ├─ jenkins-pvc.yaml
│  │  ├─ jenkins-statefulset.yaml
│  │  ├─ jenkins-service.yaml
│  │  └─ jenkins-config/
│  │     ├─ jenkins-casc-config.yaml
│  │     └─ groovy-init-scripts/
│  │        ├─ kubernetes-plugin.groovy
│  │        ├─ sonarqube-config.groovy
│  │        └─ trivy-note.groovy
│  │
│  ├─ sonar/
│  │  ├─ sonar-pvc.yaml
│  │  ├─ sonar-deployment.yaml
│  │  └─ sonar-service.yaml
│  │
│  ├─ app-staging/
│  │  ├─ app-staging-deployment.yaml
│  │  └─ app-staging-service.yaml
│  │
│  ├─ app-production/
│  │  ├─ app-prod-blue-deployment.yaml
│  │  ├─ app-prod-green-deployment.yaml
│  │  └─ app-prod-service.yaml
│  │
│  └─ helpers/
│     └─ blue-green-switch-script.yaml
│
├─ scripts/
│  ├─ blue_green_switch.sh
│  ├─ kubectl_staging_deploy.sh
│  └─ trivy_install.sh
│
└─ docs/
   ├─ pipeline-run.md
   └─ demo-video-notes.md
```

## Prerequisites

- Kubernetes cluster (e.g., Minikube, kind, k3s).
- `kubectl` configured for the cluster.
- Container registry account (Docker Hub, ECR, etc.).
- Jenkins image with:
  - Kubernetes plugin.
  - SonarQube plugin.
  - Credentials Binding plugin.
- SonarQube instance reachable from the cluster.
- Trivy CLI available in build agent container or installed at runtime.

## Setup Instructions

### 1. Create Namespaces and RBAC

Apply namespaces and RBAC manifests: [file:1]

```bash
kubectl apply -f manifests/namespaces/
kubectl apply -f manifests/rbac/
```

This creates the `jenkins`, `staging`, and `production` namespaces, a `jenkins-admin` ServiceAccount, Role/RoleBinding for managing Pods in the `jenkins` namespace, and ClusterRole/ClusterRoleBinding for deploying to `staging` and `production`.

### 2. Deploy Jenkins Master on Kubernetes

Apply Jenkins PVC, StatefulSet, Service, and configuration resources:

```bash
kubectl apply -f manifests/jenkins/jenkins-pvc.yaml
kubectl apply -f manifests/jenkins/jenkins-statefulset.yaml
kubectl apply -f manifests/jenkins/jenkins-service.yaml
```

Optionally, mount `jenkins-config` (JCasC and Groovy init scripts) via ConfigMap/volume so Jenkins auto-configures the Kubernetes cloud and SonarQube server on startup.

Access Jenkins via the NodePort (`30080`) or your cluster’s LoadBalancer.

### 3. Deploy SonarQube

```bash
kubectl apply -f manifests/sonar/sonar-pvc.yaml
kubectl apply -f manifests/sonar/sonar-deployment.yaml
kubectl apply -f manifests/sonar/sonar-service.yaml
```

Wait for the SonarQube pod to be ready, then create a SonarQube project and generate an access token. Add the token to Jenkins as a **Secret Text** credential (e.g., `sonarqube-token`) and ensure the Jenkins SonarQube plugin points to `http://sonar-qube.jenkins:9000`.

### 4. Configure Registry Credentials

Create a Docker registry credential in Jenkins (ID: `docker-registry-creds`). This is used by the Kaniko container in the pipeline to authenticate and push images to `${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}`.

### 5. Configure Kubernetes Access for Jenkins

Create a kubeconfig credential in Jenkins (ID: `kubeconfig-jenkins`) that allows deployments to `staging` and `production` namespaces. The `kubectl` container in the dynamic agent pod uses this to run `kubectl apply`, `kubectl set image`, `kubectl rollout status`, and `kubectl patch` commands.

### 6. Link Git Repository and Webhook

- Create a multibranch or pipeline job in Jenkins pointing to this GitHub repository.
- Configure GitHub webhook to POST to your Jenkins URL on `push` events (e.g., `refs/heads/main`).
- Ensure the job uses the root `Jenkinsfile`.

## Pipeline Stages

The `Jenkinsfile` defines a declarative pipeline with the following stages: [file:1]

1. **Checkout** – Pulls source code from Git.
2. **Build** – Installs dependencies and builds the Node.js application in the `build-tools` container.
3. **Test** – Runs unit tests (`npm test`) in the `build-tools` container.
4. **SonarQube Analysis** – Executes `sonar-scanner` against the `app` project; configuration is derived from `sonar-project.properties` and environment variables.
5. **Quality Gate** – Uses `waitForQualityGate()` to fail the pipeline if the SonarQube quality gate is not passing.
6. **Build & Push Image** – Uses Kaniko in the `image-builder` container to build the Docker image from `app/Dockerfile` and push it to the registry with a unique tag (`GIT_COMMIT` or `BUILD_NUMBER`).
7. **Security Scan (Trivy)** – Runs `trivy image --exit-code 1 --severity CRITICAL` on the newly built image and aborts the pipeline if critical vulnerabilities are found.
8. **Deploy to Staging** – Uses `kubectl` to apply `app-staging` manifests and update the Deployment image to the freshly built tag; waits for rollout to succeed.
9. **Production Approval** – Pauses for manual confirmation using Jenkins `input` step.
10. **Blue-Green Production Deploy** – Identifies the currently active color (`blue` or `green`) via Service selector, deploys the new image to the inactive Deployment, waits for readiness, and patches the Service selector to switch traffic to the new color. Optional rollback remains possible by switching back.

## Blue-Green Deployment Model

- Two Deployments in `production` namespace:
  - `ci-cd-app-blue` (label `color=blue`)
  - `ci-cd-app-green` (label `color=green`)
- One Service: `ci-cd-app-prod` with selector `app=ci-cd-app, color=<active>`.
- Pipeline updates the inactive Deployment with the new image and then patches the Service to point to the inactive color, effectively flipping traffic with zero downtime.

## Demo Video Requirements

For the 5–10 minute demo video: [file:1]

- Show architecture diagram (`ARCHITECTURE.png`).
- Demonstrate a `git push` triggering the Jenkins pipeline.
- Walk through the build, test, SonarQube, Trivy, staging, and blue-green stages in Jenkins.
- Show SonarQube quality gate results.
- Show registry with newly pushed image tag.
- Use `kubectl` to display Pods and Services in `jenkins`, `staging`, and `production`.
- Demonstrate production traffic switching between blue and green deployments.

## Security Notes

- Do **not** commit real secrets or credentials to this repository.
- Use Jenkins credentials for:
  - Git access (if private repository).
  - Docker registry authentication.
  - SonarQube token.
  - Kubernetes kubeconfig.
- Avoid privileged Pods and Docker-in-Docker; use Kaniko for image building inside Kubernetes.

## How to Run Locally (Example with Minikube)

1. Start Minikube:

   ```bash
   minikube start
   ```

2. Apply all manifests:

   ```bash
   kubectl apply -f manifests/namespaces/
   kubectl apply -f manifests/rbac/
   kubectl apply -f manifests/jenkins/
   kubectl apply -f manifests/sonar/
   kubectl apply -f manifests/app-staging/
   kubectl apply -f manifests/app-production/
   kubectl apply -f manifests/helpers/blue-green-switch-script.yaml
   ```

3. Expose Jenkins and SonarQube through Minikube services or ingress.
4. Configure Jenkins plugins, credentials, and the GitHub pipeline job.
5. Push a commit to `main` and observe the full pipeline execution.

---

This `README.md` should meet the assignment’s requirement for a “portfolio-quality README” with clear setup instructions and a description of the architecture and pipeline behavior. [file:1] If you share your exact registry (e.g., Docker Hub namespace) and cluster type (minikube/k3s), we can tweak the README commands accordingly.
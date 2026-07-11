pipeline {
  agent {
    kubernetes {
      yaml '''
apiVersion: v1
kind: Pod
spec:
  serviceAccountName: jenkins-admin
  containers:
    - name: build-tools
      image: node:18-alpine
      command: ["cat"]
      tty: true
      env:
        - name: SONAR_SCANNER_HOME
          value: "/opt/sonar-scanner"
    - name: image-builder
      image: gcr.io/kaniko-project/executor:debug
      command: ["cat"]
      tty: true
      volumeMounts:
        - name: kaniko-secret
          mountPath: /kaniko/.docker
    - name: kubectl
      image: bitnami/kubectl:latest
      command: ["cat"]
      tty: true
  volumes:
    - name: kaniko-secret
      secret:
        secretName: docker-registry
      '''
      defaultContainer 'build-tools'
    }
  }

  environment {
    REGISTRY         = 'your-registry.io/your-namespace'
    IMAGE_NAME       = 'jenkins-k8s-ci-cd-app'
    SONARQUBE_SERVER = 'SonarQube'          // name from groovy/JCasC
    SONAR_PROJECT_KEY   = 'jenkins-k8s-ci-cd-app'
    SONAR_PROJECT_NAME  = 'Jenkins K8s CI-CD App'
    SONAR_PROJECT_VERSION = '1.0'
  }

  options {
    timestamps()
    ansiColor('xterm')
  }

  stages {

    stage('Checkout') {
      steps {
        checkout scm
      }
    }

    stage('Build') {
      steps {
        container('build-tools') {
          sh 'cd app && npm install'
        }
      }
    }

    stage('Test') {
      steps {
        container('build-tools') {
          sh 'cd app && npm test'
        }
      }
    }

    stage('SonarQube Analysis') {
      steps {
        container('build-tools') {
          withSonarQubeEnv("${SONARQUBE_SERVER}") {
            sh '''
              cd app
              sonar-scanner \
                -Dsonar.projectKey=${SONAR_PROJECT_KEY} \
                -Dsonar.projectName="${SONAR_PROJECT_NAME}" \
                -Dsonar.projectVersion=${SONAR_PROJECT_VERSION} \
                -Dsonar.sources=src \
                -Dsonar.tests=tests \
                -Dsonar.sourceEncoding=UTF-8
            '''
          }
        }
      }
    }

    stage('Quality Gate') {
      // This stage must run after 'SonarQube Analysis'
      steps {
        timeout(time: 5, unit: 'MINUTES') {
          script {
            def qg = waitForQualityGate()
            if (qg.status != 'OK') {
              error "Pipeline aborted due to failing Quality Gate: ${qg.status}"
            }
          }
        }
      }
    }

    stage('Build & Push Image') {
      steps {
        container('image-builder') {
          withCredentials([usernamePassword(credentialsId: 'docker-registry-creds',
                                            usernameVariable: 'REG_USER',
                                            passwordVariable: 'REG_PASS')]) {
            script {
              def imageTag = env.GIT_COMMIT ?: env.BUILD_NUMBER
              env.IMAGE_TAG = imageTag
            }

            sh '''
              /kaniko/executor \
                --context app \
                --dockerfile app/Dockerfile \
                --destination ${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG} \
                --snapshotMode=redo
            '''
          }
        }
      }
    }

    stage('Security Scan (Trivy)') {
      steps {
        container('build-tools') {
          sh '''
            /usr/local/bin/trivy --version || true
            if ! command -v trivy >/dev/null 2>&1; then
              echo "Installing Trivy..."
              curl -sL https://github.com/aquasecurity/trivy/releases/latest/download/trivy_Linux-64bit.tar.gz \
                | tar -xz -C /usr/local/bin
            fi

            echo "Running Trivy scan..."
            trivy image --exit-code 1 --severity CRITICAL \
              ${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}
          '''
        }
      }
    }

    stage('Deploy to Staging') {
      steps {
        container('kubectl') {
          withCredentials([kubeconfigFile(credentialsId: 'kubeconfig-jenkins', variable: 'KUBECONFIG')]) {
            sh '''
              echo "Deploying to staging..."

              kubectl apply -n staging -f manifests/app-staging/app-staging-deployment.yaml
              kubectl apply -n staging -f manifests/app-staging/app-staging-service.yaml

              kubectl set image deployment/ci-cd-app-staging \
                app=${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG} \
                -n staging

              kubectl rollout status deployment/ci-cd-app-staging -n staging
            '''
          }
        }
      }
    }

    stage('Production Approval') {
      steps {
        script {
          input message: 'Deploy to Production?', ok: 'Deploy'
        }
      }
    }

    stage('Blue-Green Production Deploy') {
      steps {
        container('kubectl') {
          withCredentials([kubeconfigFile(credentialsId: 'kubeconfig-jenkins', variable: 'KUBECONFIG')]) {
            sh '''
              set -euo pipefail

              NAMESPACE="production"
              SERVICE_NAME="ci-cd-app-prod"

              ACTIVE_ENV=$(kubectl get svc ${SERVICE_NAME} -n ${NAMESPACE} -o jsonpath='{.spec.selector.color}')
              if [ "${ACTIVE_ENV}" = "blue" ]; then
                TARGET_ENV="green"
              else
                TARGET_ENV="blue"
              fi

              echo "Active color: ${ACTIVE_ENV}, target color: ${TARGET_ENV}"

              # Apply manifests for target env (deployment exists in manifests/app-production)
              kubectl apply -n ${NAMESPACE} -f manifests/app-production/app-prod-${TARGET_ENV}-deployment.yaml

              # Update image on target deployment
              kubectl set image deployment/ci-cd-app-${TARGET_ENV} \
                app=${REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG} \
                -n ${NAMESPACE}

              kubectl rollout status deployment/ci-cd-app-${TARGET_ENV} -n ${NAMESPACE}

              # Switch service selector
              kubectl patch svc ${SERVICE_NAME} -n ${NAMESPACE} \
                -p "{\"spec\":{\"selector\":{\"app\":\"ci-cd-app\",\"color\":\"${TARGET_ENV}\"}}}"

              echo "Switched production traffic to ${TARGET_ENV}"
            '''
          }
        }
      }
    }
  }

  post {
    success {
      echo "Pipeline completed successfully with image tag ${env.IMAGE_TAG}"
    }
    failure {
      echo "Pipeline failed. Check logs for details."
    }
  }
}
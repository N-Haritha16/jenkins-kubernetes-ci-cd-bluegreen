# Pipeline Run Walkthrough

1. Developer pushes code to `main` on GitHub.
2. GitHub webhook triggers Jenkins job.
3. Jenkins master on Kubernetes provisions a dynamic agent Pod with `build-tools` and `image-builder` containers.
4. Stages:
   - Checkout source.
   - Build and test Node.js app.
   - Run SonarQube analysis and enforce quality gate.
   - Build and push container image with Kaniko, tagged with `${GIT_COMMIT}`.
   - Run Trivy scan and fail on CRITICAL vulnerabilities.
   - Deploy to `staging` namespace and verify rollout.
   - Wait for manual production approval.
   - Perform blue-green deployment in `production` by switching Service selector from `blue` to `green` (or vice versa).
5. Verify traffic hits new version while old version remains available for rollback.
# Demo Video Notes (5–10 minutes)

- Intro: Briefly describe architecture (Jenkins on Kubernetes, dynamic agents, SonarQube, Trivy, blue-green).
- Show `ARCHITECTURE.png` diagram.
- In Jenkins UI:
  - Show job configuration with Git webhook.
  - Trigger pipeline via `git push`.
  - Walk through stages in the build console.
- Show SonarQube dashboard with project and quality gate.
- Show container registry with new image tag.
- Run `kubectl get pods -n jenkins,staging,production` to show dynamic agents and app deployments.
- Demonstrate blue-green traffic switch by hitting production LoadBalancer URL before and after deployment.
- Conclude with summary of reliability and security features.
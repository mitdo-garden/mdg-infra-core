# Your new service

| Path | What it is |
| --- | --- |
| `src/`, `Dockerfile` | the app |
| `service.yaml` | how it runs: port, size, replicas, environment variables, secrets |
| `.infra/main.tf` | the AWS resources it owns, from the platform's modules |
| `.infra/task_roles_definition.tf` | what the app may do in AWS |

## Deploy

1. Open a pull request. It builds the app and shows what would change in dev and prd.
2. Merge, then release a version:

   ```bash
   git switch main && git pull
   git tag 1.0.0 && git push origin 1.0.0
   ```

3. It deploys to dev, then opens a GitHub issue. Once an approver comments `approve`, the same version goes to prd.

**Go back to an older version:** Actions > ci-cd > Run workflow, with that version.

The paths in `public_paths` (`service.yaml`) are served at `https://api-dev.mitdo.cloud` and `https://api.mitdo.cloud`.

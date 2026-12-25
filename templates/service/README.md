# Your new service

| Path | What it is |
| --- | --- |
| `src/`, `Dockerfile` | the app |
| `service.yaml` | how it runs: port, size, replicas, environment variables, secrets |
| `infra/main.tf` | the AWS resources it owns, from the platform's modules |
| `infra/task_roles_definition.tf` | what the app may do in AWS |

## Deploy

1. Open a pull request. It builds the app and shows what would change in dev and prd.
2. Merge, then release a version to dev:

   ```bash
   git switch main && git pull
   git tag 1.0.0 && git push origin 1.0.0
   ```

3. For prd: **Actions > ci-cd > Run workflow**, choose `prd` and the version. An approver confirms it in a GitHub issue.

To go back to an older version, run the same workflow with that version.

From inside the VPC the service is at `http://<repo name>.dev.mdg.internal` and `http://<repo name>.prd.mdg.internal`.

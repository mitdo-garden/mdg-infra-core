# Runbook: move prd to another region or account

Moves the `prd` environment. The app code and the public address `https://api.mitdo.cloud` stay the same.

**prd is down from step 3 until step 6.** Plan a maintenance window. This runbook has not been tested yet: read every plan
before you approve it.

## What changes

| Where | New region, same account | New account |
| --- | --- | --- |
| `mdg-infra-core/environments/prd/versions.tf` | `region` | also `allowed_account_ids` |
| `mdg-infra-core/environments/prd/main.tf` | its own VPC, TiDB endpoint | same |
| `mdg-infra-core/environments/shared/ecr.tf` | nothing | add the account to `pull_accounts` |
| `mdg-github-workflow-central/config.json` | prd `region`, then move tag `v1` | also prd `account` |
| `mdg-infra-bootstrap` | prd region | also `prd_account_id` in `variables.tf` |
| Hostinger DNS | nothing | a new certificate record, NS records and the `api` CNAME (step 5) |
| auth-service, tempo-service | redeploy and enter the secrets again | same |

The web UI does not change: it is in the shared account and calls `api.mitdo.cloud`.

## Before you start

- **Do not just change the region or account and push.** Terraform would lose track of the old resources, which keep
  running and costing money. Destroy them first, with the old settings (step 3).
- **dev uses the TiDB endpoint that prd creates.** Destroying prd without step 1 cuts dev off from its database.
- **prd has no VPC of its own.** Its subnets are in the VPC that dev creates, so it needs one in the new place.
- **TiDB is in `eu-central-1`.** From another region, choose one: private access across regions (check that TiDB supports
  it), the public TiDB address, or a new cluster. From a new account, TiDB may have to allow the connection first.
- **New account only:** it needs the GitHub OIDC provider (`https://token.actions.githubusercontent.com`, audience
  `sts.amazonaws.com`) and the role `MdgOrgAccountAccessRole`, which bootstrap uses.

## Steps

### 1. Move the TiDB endpoint to dev

Skip this if dev no longer uses the endpoint in prd. dev has no database between the two pushes, because one VPC cannot
have two endpoints with the same private DNS name.

1. Remove `module "endpoints"` from `environments/prd/main.tf`. Push, and approve prd.
2. Add it to `environments/dev/main.tf`, with `aws.dev` and the name `mdg-dev`. The endpoint must be in zone c, so give dev
   a third private subnet with an unused number, e.g. `private_netnums = [10, 11, 15]`. Push.
3. Check that sign-in and tempos work on dev.

### 2. Save the data

- Copy the files in the bucket `mdg-prd-tempo-service-media-<account>`. It must be empty before step 3 can delete it.
- Have the values of the secrets in `/mdg/auth-service/prd/` and `/mdg/tempo-service/prd/` ready.
- The database is in TiDB, so nothing here deletes it. Dump it if you also move to a new cluster.

### 3. Destroy the old prd

Keep the old values in `config.json` and `versions.tf` until this is done.

1. Remove both services. The script deletes without asking:

   ```bash
   cd mdg-github-workflow-central
   ./scripts/destroy-service.sh tempo-service prd
   ./scripts/destroy-service.sh auth-service prd
   ```

2. In `mdg-infra-core`: Actions > terraform > Run workflow > destroy `prd`, then approve.

Do not push to `mdg-infra-core` until step 5 is ready: the next push to `main` creates prd again.

### 4. Update bootstrap and the central workflow

1. In `mdg-infra-bootstrap/variables.tf`, set `prd_region` and, for a new account, `prd_account_id`.
2. Run bootstrap with **every region written out**. Without them, `init.sh` uses `eu-west-1` for dev and prd, which is wrong,
   whatever `variables.tf` says. Read the plan before you type `yes`.

   ```bash
   ./init.sh mdg-org-terraform-infra-state-shared ap-southeast-1 eu-central-1 <new prd region>
   ```

   For a new account, the old prd pipeline roles (`mdg-prd-github-actions-*`) stay in the old account. Delete them there.
3. In `mdg-github-workflow-central/config.json`, set the prd `region` and `account`. Push to `main`, then move the tag:

   ```bash
   git tag -f v1 && git push -f origin v1
   ```

### 5. Create the new prd

Change these in `mdg-infra-core` and push them together:

- `environments/prd/versions.tf`: `region`, and `allowed_account_ids` for a new account. Leave the `backend` block as it is.
- `environments/prd/main.tf`: add `module "vpc"` as in dev, and `depends_on = [module.vpc]` in `module "subnets"`. Use another
  address range, e.g. `10.20.0.0/16`, so the two VPCs can be connected later.
- `environments/prd/main.tf`: add the TiDB endpoint for the new VPC, if you use one. Its `region` is the region of TiDB, not
  `var.region`, and its subnet must be in a zone that TiDB supports.
- `environments/shared/variables.tf`: for a new account, change `prd` in `workload_account_ids`. It then may pull the images
  and read the prd secrets.

Approve prd. While it runs:

1. The log shows `ADD THIS DNS RECORD`. Add it in Hostinger within 45 minutes, unless it is already there.
2. Same account: nothing to do, `api.aws.mitdo.cloud` follows the new load balancer.
   New account: the zone `aws.mitdo.cloud` is in the old account, which prd can no longer reach. Before you push, create
   a zone with another name in the new account, e.g. `aws-prd.mitdo.cloud`, in the same way as `environments/dns`. Add its NS
   records in Hostinger and set `alias_name` in `environments/prd/main.tf` to `api.aws-prd.mitdo.cloud`. When the run
   finishes, point the `api` CNAME to that name.

### 6. Deploy the services

1. If prd was live before, change `KMS_KID` for prd in `auth-service/service.yaml`: the new prd has a new signing key.
2. Deploy **auth-service first**, then tempo-service, which reads its public keys. Use a new version, or Actions > ci-cd >
   Run workflow with env `prd`.
3. ECS reads the secrets from Secrets Manager in the shared account, so there is nothing to copy. If prd has no values yet,
   the deploy waits up to 30 minutes for them: see "Secrets" in the README of each service.
4. Copy the saved files into the new media bucket, with the same paths.

### 7. Check

```bash
curl -s -o /dev/null -w '%{http_code}\n' https://api.mitdo.cloud/auth/.well-known/jwks.json # 200
curl -s -o /dev/null -w '%{http_code}\n' https://api.mitdo.cloud/auth/me                    # 401 without sign-in
curl -s -o /dev/null -w '%{http_code}\n' https://api.mitdo.cloud/tempos                     # 401 without sign-in
```

`503 Path is not configured` means that the service is not deployed to prd.

Then sign in at `https://mitdo.cloud`, open a tempo and play an attachment. Check that dev still works, and that nothing named
`mdg-prd-*` is left in the old place. Correct the region in the READMEs of both services.

## If a run gets stuck

- **`Still destroying...` on a security group:** another security group still refers to it, usually one of a service. Remove
  or redeploy that service. Do not cancel the run: Terraform keeps trying for a while.
- **`Error acquiring the state lock`:** a run is still going, or it was cancelled and left its lock behind. Check in Actions
  that no `mdg-infra-core` run is in progress and that the lock `ID` is the one in the error. Then delete only the lock file,
  never `terraform.tfstate`, and re-run the failed jobs:

  ```bash
  aws s3 cp s3://mdg-org-terraform-infra-state-shared/core/<env>/terraform.tfstate.tflock - --profile src # shows the ID
  aws s3 rm s3://mdg-org-terraform-infra-state-shared/core/<env>/terraform.tfstate.tflock --profile src
  ```

- **A deploy cannot find a modules version:** push the tag of `mdg-infra-terraform-modules` first, then re-run the failed jobs.

## Go back

Until step 3, revert the commits. After step 3 the old prd is gone: put the old values back in every file of the table, then
do steps 4 to 7 again.

# mdg-infra-core

Core infrastructure, provisioned by GitHub Actions through AWS OIDC.
This repo was created and seeded by `mdg-infra-bootstrap`.

| Folder | Contents |
| --- | --- |
| `environments/shared` | Amazon ECR, in the shared account |
| `environments/dev` | the VPC shared with prd (internet gateway, NAT, route tables), dev subnets, public load balancer for `https://api-dev.mitdo.cloud` |
| `environments/prd` | prd subnets in the same VPC, public load balancer for `https://api.mitdo.cloud` |
| `environments/dns` | the DNS zone `aws.mitdo.cloud`. Run by hand once, never by the pipeline |

`dev` and `prd` use the same AWS account. VPC details are published to SSM under `/mdg/common/<env>/vpc/*`.

## How changes are applied

shared runs first, then dev, then prd. Plans use a read-only role. Applies use an admin role that only `main` can assume.

- **Pull request:** plan only.
- **Merge to main:** apply shared, dev, then prd.
- **Prd:** if the plan has changes, the run opens an issue and waits 60 minutes.
  An approver (`PRD_APPROVERS` variable) comments `approve` or `deny`.
- **Destroy:** Actions > terraform > Run workflow. Destroy `prd`, then `dev`, then `shared`, or choose `all`.

## DNS

`mitdo.cloud` is at Hostinger. It hands `aws.mitdo.cloud` over to Route 53, where Terraform points a name at each load balancer:

| Public name | CNAME in Hostinger, never changes | Record managed by Terraform |
| --- | --- | --- |
| `api-dev.mitdo.cloud` | `api-dev.aws.mitdo.cloud` | the dev load balancer |
| `api.mitdo.cloud` | `api.aws.mitdo.cloud` | the prd load balancer |

A recreated load balancer needs no change in Hostinger. Redeploy the services afterwards, so they attach to it.
Never delete the zone: a new one gets new name servers, and the `aws` NS records in Hostinger would have to be replaced.

## Runbooks

- [Move prd to another region or account](docs/move-prd.md)

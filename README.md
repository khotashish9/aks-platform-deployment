# AKS platform: Terraform + Helm + GitHub Actions

Deploys a containerised app to **Azure Kubernetes Service** with:

| Concern | Implementation |
|---|---|
| Infra as code | Terraform (`infra/`), remote state in Azure Storage, per-env tfvars |
| App packaging | Helm chart (`helm/myapp`) with per-env values |
| Image registry | ACR per environment, admin user disabled, AKS pulls via kubelet identity |
| Image versioning | `sha-<short>` on every main build, `X.Y.Z` on git tags `vX.Y.Z`; deploys pinned to the **digest**; release tags locked (immutable); same digest promoted dev -> prod via `az acr import` |
| Pod -> Azure auth | **Workload Identity** (UAMI + federated credential bound to the pod's ServiceAccount) |
| Secrets | **Azure Key Vault** (RBAC mode, purge protection) mounted by the Secrets Store CSI driver, auto-rotated, optional sync to env vars |
| GitHub -> Azure auth | **OIDC federation**, no client secrets anywhere |
| Ingress | AKS managed NGINX (app routing add-on) |
| Hardening | Entra ID + Azure RBAC for Kubernetes, local accounts disabled, Cilium network policies, non-root/read-only containers, PDB, HPA, zone spread, Trivy scan before push, SBOM + provenance |
| Operations | Log Analytics + Container Insights, Key Vault audit logs, auto-upgrade (patch + node image), `helm --atomic` auto-rollback, manual rollback workflow |

```
git push main ──► Terraform workflow ──► dev apply ─► prod apply (approval)
                                   (OIDC, state in Azure Storage)

git push main ──► App CI/CD: lint ─► build+scan ─► push ACR(dev) ─► helm deploy dev
git tag v1.2.3 ─► ... ─► deploy dev ─► approval ─► az acr import → ACR(prod) ─► helm deploy prod
```

## One-time setup

1. Create a GitHub repo, copy this code in, push (workflows will fail until step 2-3 are done - that's expected).
2. `az login` as Owner, then `./scripts/bootstrap.sh <org>/<repo> centralindia`
   (state storage + Terraform OIDC identity + repo variables + `dev`/`prod` environments).
3. Edit `infra/envs/*.tfvars` (admin group object IDs, sizes, K8s version).
   In GitHub: *Settings > Environments > prod* -> add **required reviewers**.
4. Push to `main` -> **Terraform** workflow applies `dev`, then waits for approval for `prod`.
   Commit the generated `infra/.terraform.lock.hcl`.
5. Wire the deploy identity into GitHub environments:
   `./scripts/set-github-env-vars.sh dev` and `./scripts/set-github-env-vars.sh prod`
6. Put real secrets in Key Vault (placeholders were created by Terraform; you need the *Secrets Officer* role, which `admin_group_object_ids` grants):
   ```bash
   az keyvault secret set --vault-name <kv-name> --name app-db-password --value '<real value>'
   ```
7. Re-run **App CI/CD** (or push a change under `app/`) -> image built, scanned, pushed, deployed to dev.
8. Release: `git tag v1.0.0 && git push origin v1.0.0` -> dev, approval, promote to prod ACR, deploy prod.

Test: `kubectl -n myapp get ingress` then `curl http://<ingress-ip>/` ->
`{"app":"myapp","version":"1.0.0","env":"prod","db_password_injected":true}`.

## Adding another secret

1. Add its name to `key_vault_secret_names` in tfvars (or create it with `az keyvault secret set`).
2. Add `{name: <kv-secret-name>, envVar: <ENV_VAR>}` under `keyVault.secrets` in `helm/myapp/values.yaml`.

## Rollback

*Actions > Rollback* (choose env, optional Helm revision), or `helm -n myapp rollback myapp <rev>`.
Failed upgrades roll back automatically (`--atomic`).

## Hardening checklist for real production

- [ ] Private AKS cluster + self-hosted runners (or `api_server_authorized_ip_ranges`), Key Vault and ACR private endpoints (`public_network_access_enabled = false`)
- [ ] Narrow the Terraform identity (RG-scoped Contributor + constrained RBAC admin instead of subscription UAA)
- [ ] Pre-create the namespace and give the deploy identity namespace-scoped *RBAC Writer* instead of Cluster Admin
- [ ] TLS: custom domain + Key Vault certificate via the app routing add-on, DNS zone
- [ ] Image signing/verification (Notation or cosign + Azure Policy / Ratify)
- [ ] Azure Policy initiatives (Restricted baseline), Defender for Containers (`enable_defender`)
- [ ] Managed Prometheus + Grafana, alerts, budgets/cost alerts
- [ ] Backups for stateful workloads (AKS Backup), DR region/ACR geo-replication
- [ ] Branch protection + CODEOWNERS; flip Checkov `soft_fail` to `false`

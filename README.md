
# Azure DevOps Posture v2: Terraform + Bicep + Permissions Automation

This v2 starter adds **permissions automation** on top of the original bundle:
- Remove users from **Project Administrators**.
- Create a **custom project group** (e.g., `Agile Logistics Team Admins`).
- Make that group **Team Administrators** for a specific team.
- Add the group to **Contributors** for standard repo rights (least‑privilege).
- Optionally authorize **service connections** to **pipelines** programmatically.
- Apply **branch policies** (min reviewers, build validation) via Terraform.

## What’s included

```
ado-terraform-bicep-starter-v2/
├─ README.md
├─ bicep/
│  └─ ado-pool.bicep
├─ terraform/
│  ├─ providers.tf
│  ├─ variables.tf
│  ├─ ado_project.tf
│  ├─ permissions.tf          # Team, branch policies (min reviewers, build validation)
│  └─ outputs.tf
├─ pipelines/
│  ├─ ado-bootstrap.yml       # Bicep → Terraform → create WIF SC
│  └─ posture-apply.yml       # Runs permissions script (idempotent)
└─ scripts/
   ├─ create_wif_service_connection.sh
   ├─ create_wif_service_connection.ps1
   └─ ensure_group_and_acls.ps1  # Create custom group, manage memberships, set team admins, remove from PA
```

## How to run
1. **Bootstrap** (optional if already done): create agent pool + project/repo + SC using `pipelines/ado-bootstrap.yml`.
2. **Permissions posture**: create a pipeline from `pipelines/posture-apply.yml` and set variables:
   - `ADO_ORG_URL`, `ADO_PROJECT`.
   - `TEAM_NAME` (e.g., `Agile Logistics`).
   - `TEAM_ADMIN_GROUP_NAME` (e.g., `Agile Logistics Team Admins`).
   - `TEAM_USER_UPNS` (semicolon‐separated UPNs to add to the group).
   - `REMOVE_FROM_PROJECT_ADMINS_UPNS` (semicolon‐separated UPNs to remove from Project Admins).
   - `PIPELINE_IDS` (optional; semicolon separated numeric IDs).
   - `SERVICE_CONNECTION_IDS` (optional; semicolon separated GUIDs).

> The script uses the pipeline job token (**System.AccessToken**) to call ADO REST APIs—no PAT required. Enable **Allow scripts to access OAuth token**.

## References
- DevOps Infrastructure Pools (Bicep/ARM/AzAPI): https://learn.microsoft.com/en-us/azure/templates/microsoft.devopsinfrastructure/pools
- Terraform Azure DevOps provider: https://registry.terraform.io/providers/microsoft/azuredevops/latest
- ADO release notes (Workload Identity Federation details): https://learn.microsoft.com/en-us/azure/devops/release-notes

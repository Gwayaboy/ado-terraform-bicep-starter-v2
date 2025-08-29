
// terraform/ado_project.tf
resource "azuredevops_project" "proj" {
  name               = var.ado_project_name
  description        = "Managed by Terraform"
  visibility         = "private"
  version_control    = "Git"
  work_item_template = "Agile"
  features = { boards = "enabled", repositories = "enabled", pipelines = "enabled", testplans = "disabled", artifacts = "disabled" }
}
resource "azuredevops_git_repository" "repo" {
  project_id = azuredevops_project.proj.id
  name       = var.repo_name
  initialization { init_type = "Clean" }
}
resource "azuredevops_build_definition" "bootstrap" {
  project_id = azuredevops_project.proj.id
  name       = "ado-bootstrap"
  path       = "\"
  repository { repo_type = "TfsGit" repo_id = azuredevops_git_repository.repo.id branch_name = var.policy_branch yml_path = "pipelines/ado-bootstrap.yml" }
}

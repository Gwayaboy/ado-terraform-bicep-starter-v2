
// terraform/outputs.tf
output "project_id" { value = azuredevops_project.proj.id }
output "repo_id"    { value = azuredevops_git_repository.repo.id }
output "team_id"    { value = azuredevops_team.agile_logistics.id }

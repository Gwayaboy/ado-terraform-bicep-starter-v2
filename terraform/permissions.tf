
// terraform/permissions.tf
// Create the Agile Logistics team (if not already present)
resource "azuredevops_team" "agile_logistics" {
  project_id = azuredevops_project.proj.id
  name       = "Agile Logistics"
  description= "Delivery team"
}

// Branch policy: minimum reviewers on main
resource "azuredevops_branch_policy_min_reviewers" "main_min_reviewers" {
  project_id        = azuredevops_project.proj.id
  enabled           = true
  blocking          = true
  settings {
    reviewer_count     = var.min_reviewers
    submitter_can_vote = false
    last_pusher_cannot_approve = true
    build_definition_required  = false
    scope {
      repository_id  = azuredevops_git_repository.repo.id
      repository_ref = var.policy_branch
      match_type     = "Exact"
    }
  }
}

// Example build validation policy (disabled by default until you point to a real pipeline)
resource "azuredevops_branch_policy_build_validation" "main_build" {
  project_id = azuredevops_project.proj.id
  enabled    = false
  blocking   = true
  settings {
    display_name        = "CI must pass"
    build_definition_id = azuredevops_build_definition.bootstrap.id
    queue_on_source_update_only = true
    manual_queue_only   = false
    valid_duration      = 0
    scope {
      repository_id  = azuredevops_git_repository.repo.id
      repository_ref = var.policy_branch
      match_type     = "Exact"
    }
  }
}


// terraform/variables.tf
variable "ado_org_url"     { type = string  default = "https://dev.azure.com/Gwayaboy" }
variable "ado_project_name"{ type = string  default = "Projects" }
variable "repo_name"       { type = string  default = "infra" }
variable "default_branch"  { type = string  default = "main" }
variable "azdo_pat"        { type = string  default = "" sensitive = true }

variable "policy_branch"   { type = string  default = "refs/heads/main" }
variable "min_reviewers"   { type = number  default = 2 }

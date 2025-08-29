
// terraform/providers.tf
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    azuredevops = {
      source  = "microsoft/azuredevops"
      version = "~> 1.11"
    }
  }
}
provider "azuredevops" {
  org_service_url       = var.ado_org_url
  personal_access_token = var.azdo_pat
}

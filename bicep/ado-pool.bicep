
// bicep/ado-pool.bicep (same as v1)
@description('Azure region')
param location string = resourceGroup().location
@description('DevOps agent pool name')
param poolName string = 'ado-pool-westeurope'
@description('ADO org URL')
param adoOrgUrl string
@description('ADO project names the pool should appear in')
param projects array = [ 'Projects' ]
@allowed(['Stateless','Stateful'])
param agentKind string = 'Stateless'
param maximumConcurrency int = 4
var subnetResourceId = '<PUT-YOUR-SUBNET-RESOURCE-ID-HERE>'
resource pool 'Microsoft.DevOpsInfrastructure/pools@2025-01-21' = {
  name: poolName
  location: location
  identity: { type: 'SystemAssigned' }
  properties: {
    organizationProfile: {
      kind: 'AzureDevOps'
      organizations: [{ url: adoOrgUrl, projects: projects, openAccess: false, parallelism: 0 }]
    }
    agentProfile: { kind: agentKind, resourcePredictionsProfile: { kind: 'Automatic', predictionPreference: 'Balanced' } }
    maximumConcurrency: maximumConcurrency
    fabricProfile: {
      kind: 'Vmss'
      images: [{ wellKnownImageName: 'ubuntu-2204', buffer: '00:10:00' }]
      osProfile: { logonType: 'Password' }
      storageProfile: { osDiskStorageAccountType: 'Premium_LRS' }
      sku: { name: 'Standard_D4s_v5' }
      networkProfile: { subnetId: subnetResourceId }
    }
  }
}

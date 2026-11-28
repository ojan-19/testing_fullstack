// Container registry: stores the migration job's image.
param location string
param environmentName string
param suffix string

module registry 'br/public:avm/res/container-registry/registry:0.13.3' = {
  params: {
    name: 'crleave${environmentName}${suffix}' // letters and numbers only
    location: location
    enableTelemetry: false
    acrSku: 'Basic' // private endpoints need Premium (~10x the cost); access is identity-only instead
    acrAdminUserEnabled: false // no shared username/password; pushes and pulls use Entra identities
    publicNetworkAccess: 'Enabled'
    networkRuleSetDefaultAction: 'Allow' // network rules are Premium-only; Basic rejects them
  }
}

output loginServer string = registry.outputs.loginServer
output name string = registry.outputs.name

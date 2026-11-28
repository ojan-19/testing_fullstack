targetScope = 'subscription'

extension microsoftGraphV1

@description('Azure region for everything')
param location string = 'australiasoutheast'

@description('Environment name, used in resource names')
param environmentName string = 'prod'

@description('GitHub repo as owner/name, e.g. ojan-19/leave-trial')
param githubRepo string

var rgName = 'rg-leave-${environmentName}'

// 1. The resource group that will hold everything for this environment
module rg 'br/public:avm/res/resources/resource-group:0.4.4' = {
  params: {
    name: rgName
    location: location
    enableTelemetry: false
  }
}

// 2. The identity GitHub Actions signs in as, plus the trust
module githubIdentity 'br/public:avm/res/managed-identity/user-assigned-identity:0.6.0' = {
  scope: resourceGroup(rgName)
  dependsOn: [rg]
  params: {
    name: 'id-github-${environmentName}'
    location: location
    enableTelemetry: false
    federatedIdentityCredentials: [
      {
        name: 'github-${environmentName}'
        issuer: 'https://token.actions.githubusercontent.com'
        audiences: ['api://AzureADTokenExchange']
        subject: 'repo:${githubRepo}:environment:${environmentName}'
      }
    ]
  }
}

// 3. Let that identity deploy into this resource group only
module githubRole 'br/public:avm/res/authorization/role-assignment/rg-scope:0.1.1' = {
  scope: resourceGroup(rgName)
  dependsOn: [rg]
  params: {
    principalId: githubIdentity.outputs.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionIdOrName: 'Contributor'
    enableTelemetry: false
  }
}

// 4. The identity the migration job runs as (created here, not in main.bicep,
//    because it must be added to the SQL admins group below, which needs Entra rights)
module migrateIdentity 'br/public:avm/res/managed-identity/user-assigned-identity:0.6.0' = {
  scope: resourceGroup(rgName)
  dependsOn: [rg]
  params: {
    name: 'id-migrate-${environmentName}'
    location: location
    enableTelemetry: false
  }
}

// 5. Let the migration job pull its image from the registry (AcrPull, this resource group only).
//    Done here so the pipeline identity never needs permission to grant roles.
module migrateAcrPull 'br/public:avm/res/authorization/role-assignment/rg-scope:0.1.1' = {
  scope: resourceGroup(rgName)
  dependsOn: [rg]
  params: {
    principalId: migrateIdentity.outputs.principalId
    principalType: 'ServicePrincipal'
    roleDefinitionIdOrName: '7f951dda-4ed3-4680-a7ca-43fe172d538d' // AcrPull
    enableTelemetry: false
  }
}

// 6. Entra group that is the SQL server's admin.
//    Members: the migration identity (runs migrations, creates the app's database user)
//    and the admin running this bootstrap (break-glass access).
resource sqlAdmins 'Microsoft.Graph/groups@v1.0' = {
  displayName: 'sql-admins-leave-${environmentName}'
  uniqueName: 'sql-admins-leave-${environmentName}'
  mailNickname: 'sql-admins-leave-${environmentName}'
  mailEnabled: false
  securityEnabled: true
  members: {
    relationships: [
      migrateIdentity.outputs.principalId
      deployer().objectId
    ]
  }
}

output clientId string = githubIdentity.outputs.clientId
output resourceGroupName string = rgName
output sqlAdminGroupName string = sqlAdmins.displayName
output sqlAdminGroupId string = sqlAdmins.id

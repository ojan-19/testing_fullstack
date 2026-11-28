// Backend: B1 Linux plan, the web app, its identity, VNet integration.
param location string
param environmentName string
param suffix string
param appSubnetId string
param sqlServerFqdn string
param databaseName string
param appInsightsConnectionString string

// The app's own identity. User-assigned (not system-assigned) so its client ID is known
// up front and the migration job can create its database user without Graph lookups.
module appIdentity 'br/public:avm/res/managed-identity/user-assigned-identity:0.6.0' = {
  params: {
    name: 'id-app-${environmentName}'
    location: location
    enableTelemetry: false
  }
}

module plan 'br/public:avm/res/web/serverfarm:0.7.1' = {
  params: {
    name: 'asp-leave-${environmentName}'
    location: location
    enableTelemetry: false
    kind: 'linux'
    skuName: 'B1' // lowest tier with VNet integration
    skuCapacity: 1 // module default is 3 instances
    zoneRedundant: false
  }
}

module app 'br/public:avm/res/web/site:0.24.1' = {
  params: {
    name: 'app-leave-${environmentName}-${suffix}'
    location: location
    enableTelemetry: false
    kind: 'app,linux'
    serverFarmResourceId: plan.outputs.resourceId
    httpsOnly: true
    clientAffinityEnabled: false // stateless API; no sticky-session cookie
    managedIdentities: {
      userAssignedResourceIds: [appIdentity.outputs.resourceId]
    }
    virtualNetworkSubnetResourceId: appSubnetId
    outboundVnetRouting: {
      allTraffic: true // all outbound traffic (incl. DNS) goes through the VNet, so SQL resolves privately
    }
    // Turn off FTP and Kudu username/password deploys; deploys use Entra (OIDC) only
    basicPublishingCredentialsPolicies: [
      { name: 'ftp', allow: false }
      { name: 'scm', allow: false }
    ]
    siteConfig: {
      linuxFxVersion: 'NODE|24-lts'
      alwaysOn: true
      ftpsState: 'Disabled'
      minTlsVersion: '1.2'
      http20Enabled: true
    }
    configs: [
      {
        name: 'appsettings'
        properties: {
          DB_SERVER: sqlServerFqdn
          DB_NAME: databaseName
          APP_ENV: 'production' // seeds refuse to run against this
          AZURE_CLIENT_ID: appIdentity.outputs.clientId // which identity to sign in to SQL as
          APPLICATIONINSIGHTS_CONNECTION_STRING: appInsightsConnectionString
          ApplicationInsightsAgent_EXTENSION_VERSION: '~3' // auto-collect requests/errors, no code change
          SCM_DO_BUILD_DURING_DEPLOYMENT: 'false' // the pipeline ships ready-built code
        }
      }
    ]
  }
}

output appName string = app.outputs.name
output appResourceId string = app.outputs.resourceId
output appIdentityName string = appIdentity.outputs.name
output appIdentityClientId string = appIdentity.outputs.clientId

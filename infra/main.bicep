// Everything for one environment. Deployed by the pipeline into the resource group made by bootstrap.
param location string = resourceGroup().location
param environmentName string

@description('SQL region. Some subscriptions cannot create SQL in every region (e.g. Australia Southeast)')
param sqlLocation string = location

param sqlAdminGroupName string
param sqlAdminGroupId string

// Short, stable suffix for names that must be globally unique (SQL, registry, web app)
var suffix = take(uniqueString(resourceGroup().id), 6)

module network 'modules/network.bicep' = {
  params: {
    location: location
    environmentName: environmentName
  }
}

module monitoring 'modules/monitoring.bicep' = {
  params: {
    location: location
    environmentName: environmentName
  }
}

module sql 'modules/sql.bicep' = {
  params: {
    location: sqlLocation
    networkLocation: location
    environmentName: environmentName
    suffix: suffix
    sqlAdminGroupName: sqlAdminGroupName
    sqlAdminGroupId: sqlAdminGroupId
    privateEndpointSubnetId: network.outputs.privateEndpointSubnetId
    sqlDnsZoneId: network.outputs.sqlDnsZoneId
    workspaceId: monitoring.outputs.workspaceId
  }
}

module registry 'modules/registry.bicep' = {
  params: {
    location: location
    environmentName: environmentName
    suffix: suffix
  }
}

module appService 'modules/app-service.bicep' = {
  params: {
    location: location
    environmentName: environmentName
    suffix: suffix
    appSubnetId: network.outputs.appSubnetId
    sqlServerFqdn: sql.outputs.serverFqdn
    databaseName: sql.outputs.databaseName
    appInsightsConnectionString: monitoring.outputs.appInsightsConnectionString
  }
}

module migrationJob 'modules/migration-job.bicep' = {
  params: {
    location: location
    environmentName: environmentName
    jobsSubnetId: network.outputs.jobsSubnetId
    workspaceId: monitoring.outputs.workspaceId
    registryLoginServer: registry.outputs.loginServer
    sqlServerFqdn: sql.outputs.serverFqdn
    databaseName: sql.outputs.databaseName
    appIdentityName: appService.outputs.appIdentityName
    appIdentityClientId: appService.outputs.appIdentityClientId
  }
}

module staticWebApp 'modules/static-web-app.bicep' = {
  params: {
    environmentName: environmentName
    appResourceId: appService.outputs.appResourceId
    appLocation: location
  }
}

// Read by the pipeline to know where to deploy
output registryName string = registry.outputs.name
output registryLoginServer string = registry.outputs.loginServer
output jobName string = migrationJob.outputs.jobName
output appName string = appService.outputs.appName
output staticWebAppName string = staticWebApp.outputs.name
output siteUrl string = 'https://${staticWebApp.outputs.hostname}'

// Container Apps environment (inside the VNet) and the manual-trigger migration job.
param location string
param environmentName string
param jobsSubnetId string
param workspaceId string
param registryLoginServer string
param sqlServerFqdn string
param databaseName string
param appIdentityName string
param appIdentityClientId string

// Created in bootstrap (it's a member of the SQL admins group)
resource migrateIdentity 'Microsoft.ManagedIdentity/userAssignedIdentities@2024-11-30' existing = {
  name: 'id-migrate-${environmentName}'
}

module jobsEnv 'br/public:avm/res/app/managed-environment:0.17.1' = {
  params: {
    name: 'cae-leave-${environmentName}'
    location: location
    enableTelemetry: false
    infrastructureSubnetResourceId: jobsSubnetId
    internal: true // no public entry point
    publicNetworkAccess: 'Disabled'
    zoneRedundant: false
    workloadProfiles: [
      { name: 'Consumption', workloadProfileType: 'Consumption' } // pay per second of run time
    ]
    appLogsConfiguration: { destination: 'azure-monitor' }
    diagnosticSettings: [
      { workspaceResourceId: workspaceId }
    ]
  }
}

module job 'br/public:avm/res/app/job:0.7.2' = {
  params: {
    name: 'job-migrate-${environmentName}'
    location: location
    enableTelemetry: false
    environmentResourceId: jobsEnv.outputs.resourceId
    workloadProfileName: 'Consumption'
    triggerType: 'Manual' // only runs when the pipeline starts it
    manualTriggerConfig: { parallelism: 1, replicaCompletionCount: 1 }
    replicaRetryLimit: 0 // a failed migration must not silently retry
    replicaTimeout: 600
    managedIdentities: {
      userAssignedResourceIds: [migrateIdentity.id]
    }
    registries: [
      { server: registryLoginServer, identity: migrateIdentity.id }
    ]
    containers: [
      {
        name: 'migrate'
        // Placeholder. The pipeline swaps in the real image (built from backend/Dockerfile.migrate)
        // before every run, because the registry is empty on the first deploy.
        image: 'mcr.microsoft.com/k8se/quickstart-jobs:latest'
        resources: { cpu: '0.25', memory: '0.5Gi' }
        env: [
          { name: 'DB_SERVER', value: sqlServerFqdn }
          { name: 'DB_NAME', value: databaseName }
          { name: 'APP_ENV', value: 'production' }
          { name: 'AZURE_CLIENT_ID', value: migrateIdentity.properties.clientId }
          { name: 'APP_DB_USER', value: appIdentityName }
          { name: 'APP_DB_CLIENT_ID', value: appIdentityClientId }
        ]
      }
    ]
  }
}

output jobName string = job.outputs.name

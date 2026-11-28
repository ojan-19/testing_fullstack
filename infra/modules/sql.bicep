// SQL server (Entra-only, no public access), the database, and its private endpoint.
@description('Region for the SQL server itself (may differ from the network)')
param location string

@description('Region of the VNet; the private endpoint must live here')
param networkLocation string

param environmentName string
param suffix string

@description('Display name of the Entra group that administers SQL (from bootstrap)')
param sqlAdminGroupName string

@description('Object ID of that group (from bootstrap)')
param sqlAdminGroupId string

param privateEndpointSubnetId string
param sqlDnsZoneId string
param workspaceId string

var databaseName = 'leave'

module server 'br/public:avm/res/sql/server:0.23.2' = {
  params: {
    // Region is part of the unique suffix: a server name stays reserved in its old region after a failed create
    name: 'sql-leave-${environmentName}-${take(uniqueString(suffix, location), 6)}'
    location: location
    enableTelemetry: false
    minimalTlsVersion: '1.2'
    publicNetworkAccess: 'Disabled'
    administrators: {
      azureADOnlyAuthentication: true // no SQL passwords exist at all
      login: sqlAdminGroupName
      sid: sqlAdminGroupId
      principalType: 'Group'
      tenantId: tenant().tenantId
    }
    // Audit logs (who ran what) go to Log Analytics
    auditSettings: {
      state: 'Enabled'
      isAzureMonitorTargetEnabled: true
    }
    masterDatabaseDiagnosticSettings: [
      { workspaceResourceId: workspaceId }
    ]
    databases: [
      {
        name: databaseName
        sku: { name: 'Basic', tier: 'Basic' }
        maxSizeBytes: 2147483648 // 2 GB, the Basic limit (module default is 32 GB)
        availabilityZone: -1 // no zone pinning (Basic doesn't support zones)
        zoneRedundant: false
        requestedBackupStorageRedundancy: 'Local'
      }
    ]
    privateEndpoints: [
      {
        location: networkLocation
        subnetResourceId: privateEndpointSubnetId
        privateDnsZoneGroup: {
          privateDnsZoneGroupConfigs: [
            { privateDnsZoneResourceId: sqlDnsZoneId }
          ]
        }
      }
    ]
  }
}

output serverFqdn string = server.outputs.fullyQualifiedDomainName
output databaseName string = databaseName

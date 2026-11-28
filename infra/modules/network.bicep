// Private network: three subnets and the private DNS zone for SQL.
param location string
param environmentName string

module vnet 'br/public:avm/res/network/virtual-network:0.10.2' = {
  params: {
    name: 'vnet-leave-${environmentName}'
    location: location
    enableTelemetry: false
    addressPrefixes: ['10.0.0.0/16']
    subnets: [
      {
        // App Service outbound traffic leaves from here (VNet integration)
        name: 'snet-app'
        addressPrefix: '10.0.1.0/24'
        delegation: 'Microsoft.Web/serverFarms'
      }
      {
        // Private endpoints (the database's private address)
        name: 'snet-private-endpoints'
        addressPrefix: '10.0.2.0/24'
      }
      {
        // Container Apps environment for the migration job
        name: 'snet-jobs'
        addressPrefix: '10.0.4.0/23'
        delegation: 'Microsoft.App/environments'
      }
    ]
  }
}

// Makes sql-xxx.database.windows.net resolve to the private address inside the VNet
module sqlDns 'br/public:avm/res/network/private-dns-zone:0.8.1' = {
  params: {
    name: 'privatelink${environment().suffixes.sqlServerHostname}'
    enableTelemetry: false
    virtualNetworkLinks: [
      {
        virtualNetworkResourceId: vnet.outputs.resourceId
        registrationEnabled: false
      }
    ]
  }
}

output appSubnetId string = vnet.outputs.subnetResourceIds[0]
output privateEndpointSubnetId string = vnet.outputs.subnetResourceIds[1]
output jobsSubnetId string = vnet.outputs.subnetResourceIds[2]
output sqlDnsZoneId string = sqlDns.outputs.resourceId

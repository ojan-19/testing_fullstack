// Central logs (Log Analytics) and app telemetry (Application Insights).
param location string
param environmentName string

module workspace 'br/public:avm/res/operational-insights/workspace:0.16.2' = {
  params: {
    name: 'log-leave-${environmentName}'
    location: location
    enableTelemetry: false
    dataRetention: 30 // module default is 365 days, which costs more than this needs
  }
}

module appInsights 'br/public:avm/res/insights/component:0.8.0' = {
  params: {
    name: 'appi-leave-${environmentName}'
    location: location
    enableTelemetry: false
    workspaceResourceId: workspace.outputs.resourceId
    disableIpMasking: false // module default stores full user IP addresses; mask them (privacy)
  }
}

output workspaceId string = workspace.outputs.resourceId
output appInsightsConnectionString string = appInsights.outputs.connectionString

// Frontend: Standard Static Web App, linked to the backend (same-origin /api, Easy Auth lock).
param environmentName string
param appResourceId string
param appLocation string

@description('Static Web Apps only run in a few regions; the site itself is served globally')
param location string = 'eastasia'

module swa 'br/public:avm/res/web/static-site:0.9.6' = {
  params: {
    name: 'swa-leave-${environmentName}'
    location: location
    enableTelemetry: false
    sku: 'Standard' // linked backends need Standard
    stagingEnvironmentPolicy: 'Disabled' // public repo: no preview sites built from strangers' pull requests
    linkedBackend: {
      resourceId: appResourceId
      location: appLocation
    }
  }
}

output name string = swa.outputs.name
output hostname string = swa.outputs.defaultHostname

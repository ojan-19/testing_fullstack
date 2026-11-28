using 'main.bicep'

param environmentName = 'prod'

// This subscription can't create SQL in Australia Southeast; the private endpoint stays in the Southeast VNet
param sqlLocation = 'australiaeast'

// From the bootstrap outputs (sqlAdminGroupName / sqlAdminGroupId). IDs, not secrets.
param sqlAdminGroupName = 'sql-admins-leave-prod'
param sqlAdminGroupId = '92e0cd53-2016-418b-9df8-d065a03617d7'

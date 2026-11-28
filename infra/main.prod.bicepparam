using 'main.bicep'

param environmentName = 'prod'

// From the bootstrap outputs (sqlAdminGroupName / sqlAdminGroupId). IDs, not secrets.
param sqlAdminGroupName = 'sql-admins-leave-prod'
param sqlAdminGroupId = '92e0cd53-2016-418b-9df8-d065a03617d7'

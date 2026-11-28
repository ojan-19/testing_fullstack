using 'bootstrap.bicep'

param location = 'australiasoutheast'
param environmentName = 'prod'
// GitHub now identifies the repo by name AND numeric ID (owner@id/repo@id) in its sign-in token.
// Copy it from the "subject claim" line of a failed azure/login step. IDs survive renames.
param githubRepo = 'ojan-19@135716585/testing_fullstack@1474409292'

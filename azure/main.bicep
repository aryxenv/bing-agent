param name string
param aiAccountName string
param projectName string

@description('Region for the Foundry account and project.')
param location string = resourceGroup().location

param modelName string = 'gpt-5.2'
param modelVersion string = '2025-12-11'
param modelDeploymentName string = 'gpt-5.2'
param modelCapacity int = 50

@description('Tags applied to every taggable resource.')
param tags object = {
  SecurityControl: 'Ignore'
}

resource bingCustom 'Microsoft.Bing/accounts@2025-05-01-preview' = {
  name: name
  location: 'global'
  kind: 'Bing.GroundingCustomSearch'
  sku: { name: 'G2' } // G1/S1/F1 dont work
  tags: tags
  properties: {}
}

resource instance 'Microsoft.Bing/accounts/customSearchConfigurations@2025-05-01-preview' = {
  parent: bingCustom
  name: 'docsonly' // instance name must be unique
  properties: {
    allowedDomains: [
      { domain: 'https://learn.microsoft.com', includeSubPages: true, boostLevel: 'Default' }
    ]
    blockedDomains: []
    pinnedDomains: []
  }
}

resource aiAccount 'Microsoft.CognitiveServices/accounts@2025-06-01' = {
  name: aiAccountName
  location: location
  kind: 'AIServices'
  sku: { name: 'S0' }
  identity: { type: 'SystemAssigned' }
  tags: tags
  properties: {
    allowProjectManagement: true
    customSubDomainName: aiAccountName
    publicNetworkAccess: 'Enabled'
    disableLocalAuth: true
  }
}

resource project 'Microsoft.CognitiveServices/accounts/projects@2025-06-01' = {
  parent: aiAccount
  name: projectName
  location: location
  identity: { type: 'SystemAssigned' }
  tags: tags
  properties: {
    displayName: projectName
  }
}

resource modelDeployment 'Microsoft.CognitiveServices/accounts/deployments@2025-06-01' = {
  parent: aiAccount
  name: modelDeploymentName
  sku: { name: 'GlobalStandard', capacity: modelCapacity }
  tags: tags
  properties: {
    model: {
      format: 'OpenAI'
      name: modelName
      version: modelVersion
    }
  }
}

resource conn 'Microsoft.CognitiveServices/accounts/projects/connections@2025-06-01' = {
  parent: project
  name: 'bing-custom'
  properties: {
    category: 'GroundingWithCustomSearch'
    target: 'https://api.bing.microsoft.com/'
    authType: 'ApiKey'
    isSharedToAll: false
    credentials: { key: bingCustom.listKeys().key1 }
    metadata: { ApiType: 'Azure', ResourceId: bingCustom.id, location: 'global' }
  }
}

// RBAC so the caller can read the connection and create agents
@description('Object ID that runs the agent code. Empty skips RBAC.')
param principalId string = ''

@allowed(['User', 'ServicePrincipal'])
param principalType string = 'ServicePrincipal'

resource foundryUser 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(principalId)) {
  scope: aiAccount
  name: guid(aiAccount.id, principalId, '53ca6127-db72-4b80-b1b0-d745d6d5456d')
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      '53ca6127-db72-4b80-b1b0-d745d6d5456d'
    )
    principalId: principalId
    principalType: principalType
  }
}

resource projectManager 'Microsoft.Authorization/roleAssignments@2022-04-01' = if (!empty(principalId)) {
  scope: aiAccount
  name: guid(aiAccount.id, principalId, 'eadc314b-1a2d-4efa-be10-5d325db5065e')
  properties: {
    roleDefinitionId: subscriptionResourceId(
      'Microsoft.Authorization/roleDefinitions',
      'eadc314b-1a2d-4efa-be10-5d325db5065e'
    )
    principalId: principalId
    principalType: principalType
  }
}

// agent code needs this
output BING_CONNECTION_NAME string = conn.name
output BING_CONNECTION_ID string = conn.id
output BING_SEARCH_INSTANCE_NAME string = instance.name
output MODEL_DEPLOYMENT_NAME string = modelDeployment.name
output PROJECT_ENDPOINT string = 'https://${aiAccount.name}.services.ai.azure.com/api/projects/${project.name}'

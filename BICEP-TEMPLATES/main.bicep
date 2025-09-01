@description('環境名 (dev, staging, prod)')
param environment string = 'dev'

@description('リソースグループの場所')
param location string = resourceGroup().location

@description('アプリケーション名プレフィックス')
param appName string = 'techbookstore'

@description('データベース管理者パスワード')
@secure()
@minLength(12)
@maxLength(128)
@allowedPattern('^(?=.*[a-z])(?=.*[A-Z])(?=.*\\d)(?=.*[!@#\\$%\\^&\\*\\-_\\+=\\?]).{12,128}$')
param dbAdminPassword string

// 共通変数
var commonTags = {
  Environment: environment
  Application: appName
  DeployedBy: 'Bicep'
  CostCenter: 'Engineering'
  Owner: 'TechBookStore-Team'
}

var resourceSuffix = '${appName}-${environment}'

// ネットワークモジュール
module network 'modules/network.bicep' = {
  name: 'network-deployment'
  params: {
    location: location
    resourceSuffix: resourceSuffix
    tags: commonTags
  }
}

// 監視・ログ分析モジュール
module monitoring 'modules/monitoring.bicep' = {
  name: 'monitoring-deployment'
  params: {
    location: location
    resourceSuffix: resourceSuffix
    tags: commonTags
  }
}

// Key Vaultモジュール
module keyVault 'modules/keyvault.bicep' = {
  name: 'keyvault-deployment'
  params: {
    location: location
    resourceSuffix: resourceSuffix
    tags: commonTags
  }
}

// データベースモジュール
module database 'modules/database.bicep' = {
  name: 'database-deployment'
  params: {
    location: location
    resourceSuffix: resourceSuffix
    adminPassword: dbAdminPassword
    subnetId: network.outputs.databaseSubnetId
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    tags: commonTags
  }
}

// Redisモジュール
module redis 'modules/redis.bicep' = {
  name: 'redis-deployment'
  params: {
    location: location
    resourceSuffix: resourceSuffix
    subnetId: network.outputs.databaseSubnetId
    tags: commonTags
  }
}

// Container Appsモジュール
module containerApps 'modules/container-apps.bicep' = {
  name: 'container-apps-deployment'
  params: {
    location: location
    resourceSuffix: resourceSuffix
    subnetId: network.outputs.appSubnetId
    keyVaultName: keyVault.outputs.keyVaultName
    databaseConnectionString: database.outputs.connectionString
    redisConnectionString: redis.outputs.connectionString
    applicationInsightsConnectionString: monitoring.outputs.applicationInsightsConnectionString
    tags: commonTags
  }
}

// Application Gatewayモジュール
module appGateway 'modules/app-gateway.bicep' = {
  name: 'app-gateway-deployment'
  params: {
    location: location
    resourceSuffix: resourceSuffix
    subnetId: network.outputs.gatewaySubnetId
    backendFqdn: containerApps.outputs.frontendUrl
    tags: commonTags
  }
}

// セキュリティとコンプライアンス
module security 'modules/security.bicep' = {
  name: 'security-deployment'
  params: {
    location: location
    resourceSuffix: resourceSuffix
    logAnalyticsWorkspaceId: monitoring.outputs.logAnalyticsWorkspaceId
    tags: commonTags
  }
}

// 出力値
output resourceGroupName string = resourceGroup().name
output frontendUrl string = appGateway.outputs.publicUrl
output backendUrl string = containerApps.outputs.backendUrl
output keyVaultName string = keyVault.outputs.keyVaultName
output applicationInsightsInstrumentationKey string = monitoring.outputs.applicationInsightsInstrumentationKey
output logAnalyticsWorkspaceId string = monitoring.outputs.logAnalyticsWorkspaceId
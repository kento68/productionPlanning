# productionPlanning: common Eclipse source, 3 factory WAR deployment.
# Windows PowerShell 5.1 or PowerShell 7. Never modifies databases or Tomcat Context XML.
[CmdletBinding(DefaultParameterSetName='Check')]
param(
  [Parameter(Mandatory=$true)][string]$CatalinaBase,
  [Parameter(ParameterSetName='Check')][switch]$CheckOnly,
  [Parameter(Mandatory=$true, ParameterSetName='Deploy')][switch]$Deploy,
  [Parameter(Mandatory=$true, ParameterSetName='Deploy')][switch]$TomcatStopped,
  [string]$WarDirectory = ''
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function EnsureFile([string]$path, [string]$message) {
  if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "$message : $path" }
}
function EnsureFolder([string]$path, [string]$message) {
  if (-not (Test-Path -LiteralPath $path -PathType Container)) { throw "$message : $path" }
}
function HasLink([string]$path) {
  if (-not (Test-Path -LiteralPath $path)) { return $false }
  return [bool]((Get-Item -LiteralPath $path -Force).Attributes -band [IO.FileAttributes]::ReparsePoint)
}
function AssertNormalPath([string]$path) {
  if (HasLink $path) { throw "シンボリックリンク/Junction先は自動変更しません: $path" }
}

$base = (Resolve-Path -LiteralPath $CatalinaBase).Path
EnsureFolder (Join-Path $base 'webapps') 'Tomcatのwebappsがありません'
EnsureFolder (Join-Path $base 'conf/Catalina/localhost') 'Tomcatのconf/Catalina/localhostがありません'
$webapps = Join-Path $base 'webapps'
$ctxDir = Join-Path $base 'conf/Catalina/localhost'
$workDir = Join-Path $base 'work/Catalina/localhost'

if (-not $WarDirectory) {
  $built = Join-Path $PSScriptRoot '../build/factories'
  if (Test-Path -LiteralPath $built -PathType Container) { $WarDirectory = $built }
  else { throw '工場別WARが見つかりません。build-all-factories.ps1を実行するか -WarDirectory を指定してください。' }
}
$warSourceDir = (Resolve-Path -LiteralPath $WarDirectory).Path
AssertNormalPath $warSourceDir

$factoryDefs = @(
  @{Name='productionPlanning_shiga';Code='shiga';DB='production_schedule_shiga'},
  @{Name='productionPlanning_shiga_rubber';Code='shiga_rubber';DB='production_schedule_shiga_rubber'},
  @{Name='productionPlanning_yamaguchi';Code='yamaguchi';DB='production_schedule_yamaguchi'}
)
$expectedHash = $null
foreach ($item in $factoryDefs) {
  $name = $item.Name
  $source = Join-Path $warSourceDir ($name + '.war')
  EnsureFile $source '配布用WARが不足しています'
  AssertNormalPath $source
  $hash = (Get-FileHash -LiteralPath $source -Algorithm SHA256).Hash
  if ($null -eq $expectedHash) { $expectedHash = $hash }
  elseif ($expectedHash -ne $hash) { throw "3工場WARのSHA256が違います: $name" }

  $contextPath = Join-Path $ctxDir ($name + '.xml')
  EnsureFile $contextPath '既存工場Contextが見つかりません。DB設定を推測して作成しないため中止します'
  AssertNormalPath $contextPath
  [xml]$config = Get-Content -LiteralPath $contextPath -Raw -Encoding UTF8
  if ($null -eq $config.Context) { throw "Context XML形式が不正です: $contextPath" }
  if ([string]$config.Context.GetAttribute('docBase')) {
    throw "docBaseを明示設定しているためwebapps配備を中止します: $contextPath"
  }
  $factoryEnv = @($config.Context.Environment | Where-Object { $_.name -eq 'PRODUCTION_FACTORY' })
  if ($factoryEnv.Count -ne 1 -or [string]$factoryEnv[0].value -ne $item.Code) {
    throw "Context PRODUCTION_FACTORYが不一致です: $name / 期待 $($item.Code)"
  }
  $db = @($config.Context.Resource | Where-Object { $_.name -eq 'jdbc/jsp' })
  if ($db.Count -ne 1 -or -not ([string]$db[0].url -match ('(?i)/' + [regex]::Escape($item.DB) + '(?:\?|$)'))) {
    throw "Context jdbc/jspのDB名を確認できません: $name / 期待 $($item.DB)"
  }
  # 外部Contextを接続設定の正本とし、計画・ユーザー・共通マスタを別DBへ固定する。
  # DB名はURLの末尾スキーマで確認し、別工場の設定ファイルを誤配置した場合は配備を止める。
  $masterEnv = @($config.Context.Environment | Where-Object { $_.name -eq 'PRODUCTION_MASTER_JNDI' })
  if ($masterEnv.Count -ne 1 -or [string]$masterEnv[0].value -ne 'jdbc/users') {
    throw "ContextのユーザーマスタJNDIが不一致です: $name"
  }
  foreach ($required in @(
    @{Jndi='jdbc/jsp';Schema=$item.DB;ReadOnly=$false},
    @{Jndi='jdbc/users';Schema='user_master';ReadOnly=$true},
    @{Jndi='jdbc/factoryMaster';Schema='factory_part_master';ReadOnly=$false}
  )) {
    $resources = @($config.Context.Resource | Where-Object { $_.name -eq $required.Jndi })
    if ($resources.Count -ne 1) { throw "ContextのJNDI接続が不足または重複しています: $name / $($required.Jndi)" }
    $resource = $resources[0]
    if ([string]$resource.type -ne 'javax.sql.DataSource' -or [string]$resource.driverClassName -ne 'com.mysql.cj.jdbc.Driver') {
      throw "ContextのDataSource形式が不一致です: $name / $($required.Jndi)"
    }
    if (-not ([string]$resource.url -match ('(?i)/' + [regex]::Escape($required.Schema) + '(?:\?|$)'))) {
      throw "Contextの接続DBが不一致です: $name / $($required.Jndi) / 期待 $($required.Schema)"
    }
    if ($required.ReadOnly -and [string]$resource.defaultReadOnly -ne 'true') {
      throw "ユーザーマスタを読取専用にしてください: $name"
    }
  }
  foreach ($p in @((Join-Path $webapps ($name + '.war')), (Join-Path $webapps $name), (Join-Path $workDir $name))) {
    AssertNormalPath $p
  }
  $installed = Join-Path $webapps ($name + '.war')
  if (Test-Path -LiteralPath $installed -PathType Leaf) {
    $installedHash = (Get-FileHash -LiteralPath $installed -Algorithm SHA256).Hash
    if ($installedHash -eq $expectedHash) { Write-Host "OK  $name : WAR一致 / 工場DB設定正常" -ForegroundColor Green }
    else { Write-Host "OLD $name : WARが異なる / 工場DB設定正常" -ForegroundColor Yellow }
  } else { Write-Host "NEW $name : WAR未配置 / 工場DB設定正常" -ForegroundColor Yellow }
}
Write-Host "配布WAR SHA256: $expectedHash"
if (-not $Deploy) {
  Write-Host 'チェックのみ完了。WAR・Context・DBは変更していません。'
  exit 0
}

# Caller must stop Tomcat service and confirm -TomcatStopped. No auto service control.
# Install only WARs and retire their expanded directories & compiled JSP cache.
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$backup = Join-Path $base ('backup_productionPlanning_3factories_' + $stamp)
if (Test-Path -LiteralPath $backup) { throw "バックアップ先の衝突: $backup" }
New-Item -ItemType Directory -Path $backup -ErrorAction Stop | Out-Null
$moved = @()
$copied = @()
try {
  foreach ($item in $factoryDefs) {
    $name = $item.Name
    $warPath = Join-Path $webapps ($name + '.war')
    $expanded = Join-Path $webapps $name
    $cached = Join-Path $workDir $name
    $source = Join-Path $warSourceDir ($name + '.war')
    foreach ($pair in @(
      @{Path=$warPath;Suffix='war'}, @{Path=$expanded;Suffix='expanded'}, @{Path=$cached;Suffix='jsp-cache'}
    )) {
      if (Test-Path -LiteralPath $pair.Path) {
        $dest = Join-Path $backup ($name + '_' + $pair.Suffix)
        Move-Item -LiteralPath $pair.Path -Destination $dest -ErrorAction Stop
        $moved += ,@($pair.Path,$dest)
      }
    }
    Copy-Item -LiteralPath $source -Destination $warPath -ErrorAction Stop
    $copied += $warPath
    if ((Get-FileHash -LiteralPath $warPath -Algorithm SHA256).Hash -ne $expectedHash) {
      throw "配置WARのハッシュが違います: $name"
    }
    Write-Host "配置OK: $warPath" -ForegroundColor Green
  }
} catch {
  $failure = $_
  foreach ($p in $copied) { if (Test-Path -LiteralPath $p -PathType Leaf) { Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue } }
  for ($i=$moved.Count-1; $i -ge 0; $i--) {
    $entry = $moved[$i]
    if (Test-Path -LiteralPath $entry[1]) { Move-Item -LiteralPath $entry[1] -Destination $entry[0] -ErrorAction SilentlyContinue }
  }
  throw "配置失敗。可能な限り元のWAR・展開物を復元しました。詳細: $failure"
}
Write-Host "完了。旧WAR・旧展開物バックアップ: $backup" -ForegroundColor Green
Write-Host '既存Context XMLとデータベースには触れていません。Tomcatを起動して3工場のログイン・工程表・作業表を確認してください。'

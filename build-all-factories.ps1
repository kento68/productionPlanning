# 共通ｿｰｽを1回だけﾋﾞﾙﾄﾞし、3工場へ同一のﾊﾞｲﾄ列を配布する。
param([string]$ServletJar = "$env:USERPROFILE/.m2/repository/javax/servlet/javax.servlet-api/4.0.1/javax.servlet-api-4.0.1.jar", [switch]$RefreshTomcat)
$ErrorActionPreference = 'Stop'

# Avoid shipping a WAR with an old, independent Insights/Actuals/DecisionCenter menu.
$menuJsp = Join-Path $PSScriptRoot 'src/main/webapp/WEB-INF/view/common.jspf'
$menuText = Get-Content -LiteralPath $menuJsp -Raw -Encoding UTF8
if ($menuText -notmatch 'href="<%=ctx%>/DailyBoard"' -or $menuText -notmatch 'pp-20261201-entry-38') {
    throw '旧画面またはﾘﾘｰｽ識別子の混入を検出しました。ﾋﾞﾙﾄﾞを中断します。'
}
if ($menuText -match 'href="<%=ctx%>/(?:Insights|Actuals|DecisionCenter)"') {
    throw '削除済みの独立ﾒﾆｭｰが検出されました。ﾋﾞﾙﾄﾞを中断します。'
}

# 3工場は外部ContextでDBを分離する。共通WARへ工場固有のMETA-INF/context.xmlを混入させない。
$embeddedContext = Join-Path $PSScriptRoot 'src/main/webapp/META-INF/context.xml'
if (Test-Path -LiteralPath $embeddedContext) {
    throw '3工場の接続設定は外部Context XMLに置いてください。WAR内のMETA-INF/context.xmlは使用しません。'
}
# 生成領域の掃除はbuild.ps1に一本化する（単独ﾋﾞﾙﾄﾞ/3工場ﾋﾞﾙﾄﾞで同じ安全策）。
& (Join-Path $PSScriptRoot 'build.ps1') -ServletJar $ServletJar
if ($LASTEXITCODE -ne 0) { throw '共通ｿｰｽのﾋﾞﾙﾄﾞに失敗しました。' }
$baseWar = Join-Path $PSScriptRoot 'build/productionPlanning.war'
if (!(Test-Path -LiteralPath $baseWar)) { throw '共通WARが生成されていません。' }
$out = Join-Path $PSScriptRoot 'build/factories'
# Never carry an old factory WAR from a previous build into the next distribution.
if (Test-Path -LiteralPath $out) {
    $resolved = (Resolve-Path -LiteralPath $out).Path
    $expected = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot 'build/factories'))
    if ($resolved -ne $expected -or (Get-Item -LiteralPath $out).Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) {
        throw '工場別WARの生成先が想定と異なるため削除せず中止しました。'
    }
    Remove-Item -LiteralPath $out -Recurse -Force
}
New-Item -ItemType Directory -Path $out -Force | Out-Null
$sha = (Get-FileHash $baseWar -Algorithm SHA256).Hash
foreach ($factory in @('shiga','shiga_rubber','yamaguchi')) {
    $target = Join-Path $out ("productionPlanning_$factory.war")
    Copy-Item -LiteralPath $baseWar -Destination $target -Force
    if ((Get-FileHash $target -Algorithm SHA256).Hash -ne $sha) { throw "WAR整合性ｴﾗｰ：$factory" }
    Write-Host "OK: $target"
}
Write-Host "3工場のWARが完全一致しました。SHA256=$sha"
Write-Host '各工場のJNDI接続はconf/Catalina/localhostのContextで別々に設定してください。'

# 配布用の展開版を更新する場合だけ -RefreshTomcat を指定する。
# 既存ﾌｫﾙﾀﾞはﾊﾞｯｸｱｯﾌﾟへ移動し、実環境のTomcatやContextは変更しない。
if ($RefreshTomcat) {
    $parent = Split-Path -Parent $PSScriptRoot
    $target = Join-Path $parent 'productionPlanning_tomcat'
    $stage = Join-Path $PSScriptRoot 'build/war'
    $backup = Join-Path $parent ('productionPlanning_tomcat_backup_' + (Get-Date -Format 'yyyyMMdd_HHmmssfff'))
    $temp = Join-Path $parent ('productionPlanning_tomcat_stage_' + [guid]::NewGuid().ToString('N'))
    if (Test-Path -LiteralPath $target) {
        $item = Get-Item -LiteralPath $target -Force
        if (!$item.PSIsContainer -or $item.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) { throw '展開版のﾊﾟｽが不正です。' }
    }
    if (Test-Path -LiteralPath $backup) { throw '展開版ﾊﾞｯｸｱｯﾌﾟ先が既に存在します。' }
    Copy-Item -LiteralPath $stage -Destination $temp -Recurse -Force
    # 共通WARにはMETA-INFを同梱しないため、展開版の設定先を明示的に作成する。
    New-Item -ItemType Directory -Path (Join-Path $temp 'META-INF') -Force | Out-Null
    # 単独Tomcat版だけにMETA-INF/context.xmlを配置する。資格情報は設定例のままとし、3工場WARには混入させない。
    $contextExample = Join-Path $PSScriptRoot 'config/productionPlanning_tomcat.xml.example'
    $contextText = Get-Content -LiteralPath $contextExample -Raw -Encoding UTF8
    [xml]$embeddedContext = $contextText
    foreach ($resource in @($embeddedContext.Context.Resource)) {
        if ([string]$resource.username -ne 'SET_LOCALLY' -or [string]$resource.password -ne 'SET_LOCALLY') {
            throw '展開版のContext設定例に実資格情報が含まれています。'
        }
    }
    # XMLを再保存するとResource属性の改行が消えるため、docBaseだけを原文から除く。
    $docBase = [string]$embeddedContext.Context.GetAttribute('docBase')
    $docBaseAttribute = ' docBase="' + $docBase + '"'
    if ([string]::IsNullOrWhiteSpace($docBase) -or
        $contextText.IndexOf($docBaseAttribute, [StringComparison]::Ordinal) -ne
        $contextText.LastIndexOf($docBaseAttribute, [StringComparison]::Ordinal)) {
        throw '展開版Context設定例のdocBaseを一意に特定できません。'
    }
    $contextText = $contextText.Replace($docBaseAttribute, '')
    [xml]$checkedContext = $contextText
    if ($checkedContext.Context.HasAttribute('docBase')) {
        throw '展開版ContextからdocBaseを除去できませんでした。'
    }
    [IO.File]::WriteAllText((Join-Path $temp 'META-INF/context.xml'), $contextText, [Text.UTF8Encoding]::new($false))
    # Tomcat版は既存プロジェクトと同じWEB-INF/src階層を持つが、原本はproductionPlanningだけとする。
    # WARにはソースやEclipse設定を含めず、展開版を更新する際に原本から再生成する。
    # binはEclipseの出力先、workはTomcatプラグインの作業先として分離する。
    New-Item -ItemType Directory -Path (Join-Path $temp 'bin'), (Join-Path $temp 'work') -Force | Out-Null
    $tomcatSource = Join-Path $temp 'WEB-INF/src'
    New-Item -ItemType Directory -Path $tomcatSource -Force | Out-Null
    Copy-Item -Path (Join-Path $PSScriptRoot 'src/main/java/*') -Destination $tomcatSource -Recurse -Force
    $tomcatSettings = Join-Path $temp '.settings'
    New-Item -ItemType Directory -Path $tomcatSettings -Force | Out-Null
    [IO.File]::WriteAllLines((Join-Path $tomcatSettings 'org.eclipse.core.resources.prefs'),
        @('eclipse.preferences.version=1', 'encoding=UTF-8'), [Text.UTF8Encoding]::new($false))
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '.settings/org.eclipse.jdt.core.prefs') -Destination (Join-Path $tomcatSettings 'org.eclipse.jdt.core.prefs') -Force
    foreach ($entry in @(
        @{ Template='productionPlanning_tomcat.classpath'; Target='.classpath' },
        @{ Template='productionPlanning_tomcat.tomcatplugin'; Target='.tomcatplugin' },
        @{ Template='productionPlanning_tomcat.project'; Target='.project' }
    )) {
        $template = Join-Path $PSScriptRoot ('config/' + $entry.Template)
        if (!(Test-Path -LiteralPath $template -PathType Leaf)) { throw "展開版のEclipse設定が見つかりません: $template" }
        Copy-Item -LiteralPath $template -Destination (Join-Path $temp $entry.Target) -Force
    }
    $moved = $false
    try {
        if (Test-Path -LiteralPath $target) { Move-Item -LiteralPath $target -Destination $backup; $moved = $true }
        Move-Item -LiteralPath $temp -Destination $target
    } catch {
        if ($moved -and !(Test-Path -LiteralPath $target)) { Move-Item -LiteralPath $backup -Destination $target }
        throw
    }
    Write-Host "展開版更新: $target"
    if ($moved) { Write-Host "旧展開版: $backup" }
}

param(
    [string]$ServletJar = "$env:USERPROFILE/.m2/repository/javax/servlet/javax.servlet-api/4.0.1/javax.servlet-api-4.0.1.jar"
)
$ErrorActionPreference = 'Stop'
# Java17ﾊﾞｲﾄｺｰﾄﾞを生成する。TomcatのServlet APIはｺﾝﾊﾟｲﾙ時だけ使用しWARへ同梱しない。
$projectRoot = $PSScriptRoot
$buildRoot = Join-Path $projectRoot 'build'
# 単独ﾋﾞﾙﾄﾞ時も古いJSP/CSS/JSを持ち越さない。生成領域全体を安全確認後に掃除する。
$stage = Join-Path $buildRoot 'war'
$classes = Join-Path $stage 'WEB-INF/classes'
if (Test-Path -LiteralPath $stage) {
    $resolvedStage=(Resolve-Path -LiteralPath $stage).Path
    $expectedStage=[IO.Path]::GetFullPath((Join-Path $projectRoot 'build/war'))
    if ($resolvedStage -ne $expectedStage -or (Get-Item -LiteralPath $stage).Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) {
        throw '生成Web領域のﾊﾟｽが想定と異なるため、削除せず停止しました。'
    }
    Remove-Item -LiteralPath $stage -Recurse -Force
}
New-Item -ItemType Directory -Force $classes | Out-Null
Copy-Item -Path (Join-Path $projectRoot 'src/main/webapp/*') -Destination (Join-Path $buildRoot 'war') -Recurse -Force
# 既存の配布WARと同じようにMySQL JDBCﾄﾞﾗｲﾊﾞを同梱する。
# 開発用server-libにのみ原本を置き、ｿｰｽ内で二重管理しない。
$jdbcDriver = Join-Path $projectRoot 'server-lib/mysql-connector-j-8.2.0.jar'
if (!(Test-Path -LiteralPath $jdbcDriver)) { throw 'MySQL JDBCﾄﾞﾗｲﾊﾞが見つかりません。' }
$warLib = Join-Path $buildRoot 'war/WEB-INF/lib'
New-Item -ItemType Directory -Path $warLib -Force | Out-Null
Copy-Item -LiteralPath $jdbcDriver -Destination $warLib -Force
$libs = Join-Path $projectRoot 'src/main/webapp/WEB-INF/lib'
if (!(Test-Path -LiteralPath $ServletJar)) { throw 'Tomcat9のservlet-api.jarを -ServletJar で指定してください。' }
# javacの引数ﾌｧｲﾙはWindowsの既定文字ｺｰﾄﾞで読まれるため、相対ASCIIﾊﾟｽにする。
# 日本語名を含む作業場所でもJava17のｿｰｽ読込を失敗させない。
$sources = Get-ChildItem (Join-Path $projectRoot 'src/main/java') -Filter '*.java' -Recurse | ForEach-Object { '"' + $_.FullName.Substring($projectRoot.Length + 1).Replace('\','/') + '"' }
$argFile = Join-Path $buildRoot 'sources.txt'
[IO.File]::WriteAllLines($argFile, $sources, [Text.UTF8Encoding]::new($false))
$previousLocation = Get-Location
try {
    Set-Location -LiteralPath $projectRoot
    & javac --release 17 -encoding UTF-8 -cp "$ServletJar;$libs/*" -d $classes "@$argFile"
} finally { Set-Location -LiteralPath $previousLocation }
if ($LASTEXITCODE -ne 0) { throw 'Javaｺﾝﾊﾟｲﾙに失敗しました。' }
# Eclipseの公開先build/classesにも同じclassを置き、旧classの混入を防ぐ。
$eclipseClasses = Join-Path $buildRoot 'classes'
if (Test-Path -LiteralPath $eclipseClasses) {
    $resolvedClasses=(Resolve-Path -LiteralPath $eclipseClasses).Path
    $expectedClasses=[IO.Path]::GetFullPath((Join-Path $projectRoot 'build/classes'))
    if ($resolvedClasses -ne $expectedClasses -or (Get-Item -LiteralPath $eclipseClasses).Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) {
        throw 'Eclipse出力先のﾊﾟｽが想定と異なるため、削除せず停止しました。'
    }
    Remove-Item -LiteralPath $eclipseClasses -Recurse -Force
}
Copy-Item -LiteralPath $classes -Destination $eclipseClasses -Recurse -Force
# 同じｿｰｽから再生成したWARの時刻差で配備差分が誤検出されないよう、格納時刻を固定する。
& jar --create --date=2000-01-01T00:00:00Z --file (Join-Path $buildRoot 'productionPlanning.war') -C (Join-Path $buildRoot 'war') .
if ($LASTEXITCODE -ne 0) { throw 'WAR作成に失敗しました。' }
# 共通配布WARも同時に更新する。
Copy-Item -LiteralPath (Join-Path $buildRoot 'productionPlanning.war') -Destination (Join-Path $projectRoot 'productionPlanning.war') -Force
Write-Output (Join-Path $buildRoot 'productionPlanning.war')

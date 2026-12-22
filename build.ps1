param(
    [Parameter(Mandatory)][string]$EdtHome,
    [Parameter(Mandatory)][string]$JdkHome
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$jdkBin = Join-Path (Resolve-Path $JdkHome).Path 'bin'
$edt = (Resolve-Path $EdtHome).Path
$configuration = Join-Path $edt 'configuration'
$bundleList = Join-Path $configuration 'org.eclipse.equinox.simpleconfigurator/bundles.info'
$bundlePaths = @{}
foreach ($entry in Get-Content -LiteralPath $bundleList) {
    if ($entry.StartsWith('#')) { continue }
    $fields = $entry.Split(',')
    if ($fields.Length -lt 3) { continue }
    $location = $fields[2]
    $bundlePaths[$fields[0]] = if ($location.StartsWith('file:/')) {
        ([Uri]$location).LocalPath
    } else {
        Join-Path $edt $location
    }
}
$classpath = @(
    'org.eclipse.core.commands', 'org.eclipse.ui', 'org.eclipse.ui.workbench',
    'org.eclipse.e4.ui.model.workbench', 'org.eclipse.jface', 'org.eclipse.swt',
    'org.eclipse.swt.win32.win32.x86_64', 'org.eclipse.equinox.common',
    'org.eclipse.equinox.preferences', 'org.eclipse.e4.core.services',
    'org.eclipse.e4.ui.workbench', 'org.osgi.service.prefs', 'org.osgi.service.event'
) | ForEach-Object {
    if (-not $bundlePaths.ContainsKey($_)) { throw "Missing EDT bundle: $_" }
    $bundlePaths[$_]
}
$work = Join-Path $root 'target'
$classes = Join-Path $work 'classes'
$version = (Select-String -LiteralPath (Join-Path $root 'META-INF/MANIFEST.MF') -Pattern '^Bundle-Version: (.+)$').Matches[0].Groups[1].Value
$repo = Join-Path $root "dist/site-$version"
$plugins = Join-Path $repo 'plugins'
New-Item -ItemType Directory -Force $classes,$plugins | Out-Null
$manifest = Join-Path $root 'META-INF/MANIFEST.MF'
$sources = Get-ChildItem (Join-Path $root 'src') -Recurse -Filter '*.java' | ForEach-Object FullName
$version = (Select-String -LiteralPath $manifest -Pattern '^Bundle-Version: (.+)$').Matches[0].Groups[1].Value
$bundle = Join-Path $plugins "io.github.liubrom.edt.statuscontrols_$version.jar"

& "$jdkBin/javac.exe" -encoding UTF-8 -cp ($classpath -join ';') -d $classes $sources
if ($LASTEXITCODE) { throw 'javac failed' }
& "$jdkBin/jar.exe" --create --file $bundle --manifest $manifest -C $root plugin.xml -C $classes io
if ($LASTEXITCODE) { throw 'jar failed' }

$featureDir = Join-Path $repo 'features'
$featureSource = Join-Path $work 'feature.xml'
New-Item -ItemType Directory -Force $featureDir | Out-Null
@"
<?xml version="1.0" encoding="UTF-8"?>
<feature id="io.github.liubrom.edt.statuscontrols.feature" label="EDT Status Controls" version="$version" provider-name="EDT Status Controls">
  <license url="https://www.eclipse.org/legal/epl-2.0/">Eclipse Public License - v 2.0</license>
  <plugin id="io.github.liubrom.edt.statuscontrols" version="$version" unpack="false"/>
</feature>
"@ | Set-Content -LiteralPath $featureSource -Encoding UTF8
& "$jdkBin/jar.exe" --create --no-manifest --file (Join-Path $featureDir "io.github.liubrom.edt.statuscontrols.feature_$version.jar") -C $work feature.xml
if ($LASTEXITCODE) { throw 'Feature packaging failed' }
$launcher = Get-ChildItem (Join-Path $edt 'plugins') -Filter 'org.eclipse.equinox.launcher_*.jar' | Select-Object -First 1
$startup = ([Uri]$bundlePaths['org.eclipse.equinox.simpleconfigurator']).AbsoluteUri
$configUrl = ([Uri]$bundleList).AbsoluteUri
$repoUri = ([Uri]::new($repo)).AbsoluteUri
foreach ($name in 'content.jar', 'artifacts.jar') {
    $metadata = Join-Path $repo $name
    if (Test-Path -LiteralPath $metadata) { Remove-Item -LiteralPath $metadata }
}
$publisherConfig = Join-Path $work 'publisher'
New-Item -ItemType Directory -Force $publisherConfig | Out-Null

& "$jdkBin/java.exe" "-Dosgi.framework=$(([Uri]$bundlePaths['org.eclipse.osgi']).AbsoluteUri)" `
    "-Dosgi.bundles=reference:${startup}@1:start" `
    "-Dorg.eclipse.equinox.simpleconfigurator.configUrl=$configUrl" `
    -jar $launcher.FullName -configuration $publisherConfig -install $edt -nosplash `
    -application org.eclipse.equinox.p2.publisher.FeaturesAndBundlesPublisher `
    -metadataRepository $repoUri -artifactRepository $repoUri -metadataRepositoryName "EDT Status Controls" -artifactRepositoryName "EDT Status Controls" -source $repo -compress -publishArtifacts
if ($LASTEXITCODE) { throw 'p2 publisher failed' }
foreach ($name in 'content.jar', 'artifacts.jar') {
    if (-not (Test-Path -LiteralPath (Join-Path $repo $name))) { throw "Missing p2 repository file: $name" }
}
$category = Join-Path $work 'category.xml'
@"
<?xml version="1.0" encoding="UTF-8"?>
<site>
  <feature id="io.github.liubrom.edt.statuscontrols.feature" version="$version" url="features/io.github.liubrom.edt.statuscontrols.feature_$version.jar">
    <category name="edt.status.controls"/>
  </feature>
  <category-def name="edt.status.controls" label="EDT Status Controls"/>
</site>
"@ | Set-Content -LiteralPath $category -Encoding UTF8
$categoryUri = ([Uri]::new($category)).AbsoluteUri
& "$jdkBin/java.exe" "-Dosgi.framework=$(([Uri]$bundlePaths['org.eclipse.osgi']).AbsoluteUri)" `
    "-Dosgi.bundles=reference:${startup}@1:start" `
    "-Dorg.eclipse.equinox.simpleconfigurator.configUrl=$configUrl" `
    -jar $launcher.FullName -configuration $publisherConfig -install $edt -nosplash `
    -application org.eclipse.equinox.p2.publisher.CategoryPublisher `
    -metadataRepository $repoUri -categoryDefinition $categoryUri -categoryQualifier edt.status.controls -compress
if ($LASTEXITCODE) { throw 'p2 category publisher failed' }
@"
version=1
metadata.repository.factory.order=content.xml,\!
artifact.repository.factory.order=artifacts.xml,\!
"@ | Set-Content -LiteralPath (Join-Path $repo 'p2.index') -Encoding ascii

$archive = Join-Path $root "dist/edt-status-controls-$version-update-site.zip"
Compress-Archive -Path (Join-Path $repo '*') -DestinationPath $archive -Force
Write-Output $archive

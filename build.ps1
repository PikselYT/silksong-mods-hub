# Buduje stronę (docs\index.html z listy w docs\mody.json) i instalator release\SilksongMody.exe.
# Uruchom: powershell -ExecutionPolicy Bypass -File build.ps1
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$NoPause = $true
. "$root\instalator\wspolne.ps1"
Add-Type -AssemblyName System.IO.Compression.FileSystem, System.Web
$utf8 = New-Object Text.UTF8Encoding $false
$K = [IO.File]::ReadAllText("$root\docs\mody.json", [Text.Encoding]::UTF8) | ConvertFrom-Json
function ConvertTo-Html5([string]$s) { [Web.HttpUtility]::HtmlEncode($s) }

# strona
$grot = '<svg aria-hidden="true"><use href="#grot"/></svg>'
$lista = foreach ($m in $K.mody) { "      <button class=`"poz`" type=`"button`" data-mod=`"$($m.folder)`">$grot<span>$(ConvertTo-Html5 $m.nazwa)</span>$grot</button>" }
$mody = foreach ($m in $K.mody) {
    $z = @($m.zrzuty)
    foreach ($x in $z) { if (-not (Test-Path "$root\docs\img\$($x.plik)")) { throw "Brakuje zrzutu docs\img\$($x.plik)" } }
    $mini = for ($i = 0; $i -lt $z.Count; $i++) { "<button type=`"button`" aria-label=`"$(ConvertTo-Html5 $z[$i].opis)`" aria-pressed=`"$(([string]($i -eq 0)).ToLower())`"><img src=`"img/$($z[$i].plik)`" alt=`"`" width=`"112`" height=`"63`"></button>" }
    $wiecej = if ($m.strona) { $m.strona } else { "https://github.com/$($m.repo)" }
    @"
    <article class="mod" id="$($m.folder)" aria-label="$(ConvertTo-Html5 $m.nazwa)">
      <img class="duzy" src="img/$($z[0].plik)" alt="$(ConvertTo-Html5 $z[0].opis)" width="1600" height="900">
      <div class="pod">
        <div><p>$(ConvertTo-Html5 $m.opis)</p><p><a href="$wiecej">Więcej o modzie $(ConvertTo-Html5 $m.nazwa)</a></p></div>
        <div class="miniatury">$($mini -join '')</div>
      </div>
    </article>
"@
}
$html = [IO.File]::ReadAllText("$root\strona\szablon.html", [Text.Encoding]::UTF8).Replace('<!-- LISTA -->', ($lista -join "`n")).Replace('<!-- MODY -->', ($mody -join "`n"))
[IO.File]::WriteAllText("$root\docs\index.html", $html.Replace("`r`n", "`n"), $utf8)

# instalator
$bep = "$root\build\cache\$($K.bepinex.plik)"
New-Item -ItemType Directory -Force "$root\build\cache", "$root\release" | Out-Null
if (-not (Test-Path $bep)) { Invoke-WebRequest -Uri $K.bepinex.adres -OutFile $bep -UseBasicParsing }
if ((Get-Sha256 $bep) -ne $K.bepinex.sha256) { throw "Zła suma kontrolna BepInEx" }
$zip = "$root\build\paczka.zip"
if (Test-Path $zip) { Remove-Item $zip }
$z = [IO.Compression.ZipFile]::Open($zip, 'Create')
foreach ($f in "$root\instalator\wspolne.ps1", "$root\instalator\menedzer.ps1", "$root\instalator\okno.ps1", "$root\docs\mody.json", "$root\LICENSE", "$root\THIRD-PARTY-NOTICES.md", $bep) {
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $f, (Split-Path -Leaf $f))
}
$z.Dispose()
$exe = "$root\release\SilksongMody.exe"
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
& $csc /nologo /target:winexe /optimize+ /codepage:65001 "/out:$exe" "/resource:$zip,paczka.zip" /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll /r:System.Windows.Forms.dll "$root\instalator\Instalator.cs"
if ($LASTEXITCODE -ne 0) { throw "kompilacja instalatora nie powiodła się" }
$suma = "{0} *SilksongMody.exe" -f (Get-Sha256 $exe)
[IO.File]::WriteAllText("$root\release\SHA256SUMS.txt", "$suma`n", $utf8)
"$suma ({0:N0} KB)" -f ((Get-Item $exe).Length / 1KB)

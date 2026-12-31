# Buduje stronę (docs\index.html i docs\pl\index.html z listy w docs\mody.json) i instalator release\SilksongModsHub.exe.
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

# strona: angielska w docs\index.html, polska w docs\pl\index.html. W szablonie [[polski||angielski]] i {{baza}} (ścieżka do docs).
$grot = '<svg aria-hidden="true"><use href="#grot"/></svg>'
$szablon = [IO.File]::ReadAllText("$root\strona\szablon.html", [Text.Encoding]::UTF8)
foreach ($j in "en", "pl") {
    $baza = if ($j -eq "pl") { "../" } else { "" }
    $numer = if ($j -eq "pl") { 1 } else { 2 }
    function Tekst($o, [string]$pole) { ConvertTo-Html5 $(if ($j -eq "en") { $o.en.$pole } else { $o.$pole }) }
    # kolejność jak w oknie instalatora: mody w języku strony, potem dla innego języka, na końcu zapowiedzi
    $wydane = @($K.mody | Where-Object { -not $_.zapowiedz })
    $kolejne = @($wydane | Where-Object { -not $_.jezyk -or $_.jezyk -eq $j }) + @($wydane | Where-Object { $_.jezyk -and $_.jezyk -ne $j }) + @($K.mody | Where-Object { $_.zapowiedz })
    $wkrotce = "<small>$(if ($j -eq "pl") { "w przygotowaniu" } else { "coming soon" })</small>"
    $lista = foreach ($m in $kolejne) { "      <button class=`"poz`" type=`"button`" data-mod=`"$($m.folder)`">$grot<span>$(Tekst $m nazwa)$(if ($m.zapowiedz) { $wkrotce })</span>$grot</button>" }
    $mody = foreach ($m in $kolejne) {
        if (-not $m.zapowiedz -and -not $m.strona) { throw "Brakuje adresu strony moda: $($m.nazwa)" }
        $z = @($m.zrzuty | ForEach-Object { [pscustomobject]@{ Plik = $(if ($j -eq "en" -and $_.plikEn) { $_.plikEn } else { $_.plik }); Opis = ConvertTo-Html5 $(if ($j -eq "en") { $_.en } else { $_.opis }) } })
        foreach ($x in $z) { if (-not $x.Opis -or -not (Test-Path "$root\docs\img\$($x.Plik)")) { throw "Brakuje zrzutu albo opisu: $($x.Plik) ($j)" } }
        $mini = for ($i = 0; $i -lt $z.Count; $i++) { "<button type=`"button`" aria-label=`"$($z[$i].Opis)`" aria-pressed=`"$(([string]($i -eq 0)).ToLower())`"><img src=`"${baza}img/$($z[$i].Plik)`" alt=`"`" width=`"112`" height=`"63`" loading=`"lazy`"></button>" }
        $nazwa = Tekst $m nazwa
        $strona = if ($j -eq "en" -and $m.en.strona) { $m.en.strona } else { $m.strona }
        $linki = if ($m.zapowiedz) {
                $link = if ($strona) { "<a href=`"$strona`">$(if ($j -eq "pl") { "Strona moda: $nazwa" } else { "$nazwa page" })</a>" }
                "$(if ($j -eq "pl") { "Jeszcze nie wydany, pojawi się w tym samym instalatorze." } else { "Not released yet, it will appear in the same installer." }) $link".Trim()
            }
            elseif ($j -eq "pl") { "<a href=`"$strona`">Strona moda: $nazwa</a><a href=`"https://github.com/$($m.repo)/releases/latest`">Pobierz tylko ten mod</a>" }
            else { "<a href=`"$strona`">$nazwa page</a><a href=`"https://github.com/$($m.repo)/releases/latest`">Download only this mod</a>" }
        @"
    <article class="mod" id="$($m.folder)" aria-labelledby="t-$($m.folder)">
      <h2 id="t-$($m.folder)">$nazwa$(if ($m.zapowiedz) { $wkrotce })</h2>
      <img class="duzy" src="${baza}img/$($z[0].Plik)" alt="$($z[0].Opis)" width="1600" height="900"$(if ($m -ne $kolejne[0]) { ' loading="lazy"' })>
      <div class="pasek"><p class="podpis" aria-hidden="true">$($z[0].Opis)</p><div class="miniatury">$($mini -join '')</div></div>
      <p class="opis">$(Tekst $m opis)</p>
      <p class="linki">$linki</p>
    </article>
"@
    }
    $html = [regex]::Replace($szablon, '(?s)\[\[(.*?)\|\|(.*?)\]\]', { param($t) $t.Groups[$numer].Value }.GetNewClosure())
    $html = $html.Replace('{{baza}}', $baza).Replace('<!-- LISTA -->', ($lista -join "`n")).Replace('<!-- MODY -->', ($mody -join "`n"))
    $cel = if ($j -eq "pl") { "$root\docs\pl" } else { "$root\docs" }
    New-Item -ItemType Directory -Force $cel | Out-Null
    [IO.File]::WriteAllText("$cel\index.html", $html.Replace("`r`n", "`n"), $utf8)
}

# instalator
$bep = "$root\build\cache\$($K.bepinex.plik)"
New-Item -ItemType Directory -Force "$root\build\cache", "$root\release" | Out-Null
if (-not (Test-Path $bep)) { Invoke-WebRequest -Uri $K.bepinex.adres -OutFile $bep -UseBasicParsing }
if ((Get-Sha256 $bep) -ne $K.bepinex.sha256) { throw "Zła suma kontrolna BepInEx" }
$zip = "$root\build\paczka.zip"
if (Test-Path $zip) { Remove-Item $zip }
$z = [IO.Compression.ZipFile]::Open($zip, 'Create')
foreach ($f in "$root\instalator\wspolne.ps1", "$root\instalator\menedzer.ps1", "$root\instalator\okno.ps1", "$root\instalator\ikona.ico", "$root\docs\mody.json", "$root\LICENSE", "$root\THIRD-PARTY-NOTICES.md", $bep) {
    [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $f, (Split-Path -Leaf $f))
}
$z.Dispose()
$exe = "$root\release\SilksongModsHub.exe"
$csc = Join-Path $env:WINDIR "Microsoft.NET\Framework64\v4.0.30319\csc.exe"
& $csc /nologo /target:winexe /optimize+ /codepage:65001 "/win32icon:$root\instalator\ikona.ico" "/out:$exe" "/resource:$zip,paczka.zip" /r:System.IO.Compression.dll /r:System.IO.Compression.FileSystem.dll /r:System.Windows.Forms.dll "$root\instalator\Instalator.cs"
if ($LASTEXITCODE -ne 0) { throw "kompilacja instalatora nie powiodła się" }
$suma = "{0} *SilksongModsHub.exe" -f (Get-Sha256 $exe)
[IO.File]::WriteAllText("$root\release\SHA256SUMS.txt", "$suma`n", $utf8)
"$suma ({0:N0} KB)" -f ((Get-Item $exe).Length / 1KB)

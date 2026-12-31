# Test prawdziwych paczek z release/ czterech modów na atrapie gry: instalacja, zwykłe używanie, odinstalowanie w różnej kolejności.
# Nie dotyka prawdziwej gry. W kopiach skryptów zmienia się tylko nazwa pliku gry, więc test działa także wtedy, gdy ktoś gra.
# Uruchom: powershell -NoProfile -ExecutionPolicy Bypass -File testy\paczki.ps1 [-Poprzednia SilksongPL-2.1.4.zip]
param([string]$Czesc = "", [string]$Poprzednia = "")
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
$czesci = "samo", "odpowiedz-nie", "pl-pierwsze", "pl-ostatnie", "cudze", "poprzednia", "odmowy"
$me = $MyInvocation.MyCommand.Path
if (-not $Czesc) {
    $jobs = foreach ($c in $czesci) {
        $out = [IO.Path]::GetTempFileName()
        $p = Start-Process powershell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$me`" -Czesc $c -Poprzednia `"$Poprzednia`"" -NoNewWindow -PassThru -RedirectStandardOutput $out
        [void]$p.Handle
        [pscustomobject]@{ P = $p; Out = $out }
    }
    $zle = 0
    foreach ($j in $jobs) { $j.P.WaitForExit(); [IO.File]::ReadAllText($j.Out, [Text.Encoding]::UTF8).TrimEnd(); Remove-Item $j.Out; if ($j.P.ExitCode -ne 0) { $zle++ } }
    if ($zle) { Write-Host "Części z błędami: $zle"; exit 1 }
    exit 0
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$narzedzia = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $me))
$praca = Join-Path ([IO.Path]::GetTempPath()) ("paczki-test-" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
$env:PIKSELYT_JEZYK = "pl"
# każda część ma własny folder tymczasowy, bo Odinstaluj.bat kopiuje tam skrypt pod stałą nazwą
New-Item -ItemType Directory -Force "$praca\tmp" | Out-Null
$env:TEMP = "$praca\tmp"; $env:TMP = "$praca\tmp"
$script:bledy = 0
$exe = "Atrapa Silksonga"
$mody = @(
    @{ repo = "silksong-po-polsku"; folder = "SilksongPL"; id = "pikselyt.silksong.pl" }
    @{ repo = "silksong-stats"; folder = "SilksongStats"; id = "pikselyt.silksong.stats" }
    @{ repo = "silksong-qol"; folder = "SilksongQol"; id = "pikselyt.silksong.qol" }
    @{ repo = "silksong-boss-rematch"; folder = "SilksongBosses"; id = "pikselyt.silksong.bosses" })
$pl, $stats, $qol, $boss = $mody

function Sprawdz([string]$co, $warunek) { if ($warunek) { Write-Host "  ok    $co" } else { Write-Host "  BŁĄD  $co"; $script:bledy++ } }
function Zapisz([string]$p, [string]$t) { New-Item -ItemType Directory -Force (Split-Path -Parent $p) | Out-Null; [IO.File]::WriteAllText($p, $t, (New-Object Text.UTF8Encoding $false)) }
function Suma([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash }
function Stan([string]$g) { (Get-ChildItem -LiteralPath $g -Recurse -Force | Sort-Object FullName | ForEach-Object { $_.FullName.Substring($g.Length) + $(if (-not $_.PSIsContainer) { "=" + (Suma $_.FullName) }) }) -join "`n" }
function Podmien([string]$folder, [bool]$zmien = $true) {
    if (-not $zmien) { return }
    foreach ($f in Get-ChildItem -LiteralPath $folder -Recurse -File | Where-Object { $_.Extension -eq ".ps1" -or $_.Name -eq "mod.json" }) {
        $t = [IO.File]::ReadAllText($f.FullName)
        $t = $t.Replace('$GameName = "Hollow Knight Silksong"', "`$GameName = `"$exe`"").Replace('${GameName}_Data', 'Hollow Knight Silksong_Data')
        $t = [regex]::Replace($t, '("exe"\s*:\s*)"Hollow Knight Silksong"', "`$1`"$exe`"")
        [IO.File]::WriteAllText($f.FullName, $t, (New-Object Text.UTF8Encoding ($f.Extension -eq ".ps1")))
    }
}
function Paczka($m, [bool]$zmien = $true) {
    $zip = Get-ChildItem "$narzedzia\$($m.repo)\release\$($m.folder)-*.zip" | Where-Object { $_.Name -notmatch "sam-plugin" } | Select-Object -First 1
    $d = "$praca\paczki\$($m.folder)$zmien"
    if (-not (Test-Path $d)) { [IO.Compression.ZipFile]::ExtractToDirectory($zip.FullName, $d); Podmien $d $zmien }
    (Get-ChildItem $d -Recurse -Filter install.ps1 | Select-Object -First 1).DirectoryName
}
function Gra([string]$n, [string]$nazwa = $exe) {
    $g = "$praca\Gry żółte (x86)\$n"
    Zapisz "$g\$nazwa.exe" "atrapa"; Zapisz "$g\Hollow Knight Silksong_Data\Managed\Assembly-CSharp.dll" "atrapa"
    $g
}
function Uruchom([string]$skrypt, [string[]]$arg) {
    $t = & powershell -NoProfile -ExecutionPolicy Bypass -File $skrypt @arg -NoPause 2>&1 | Out-String
    [pscustomobject]@{ Kod = $LASTEXITCODE; Tekst = $t }
}
function Zainstaluj($m, [string]$g) { Uruchom "$(Paczka $m)\install.ps1" @("-GameDir", $g) }
# Tak jak gracz: dwuklik w Odinstaluj.bat w folderze moda. Folderu gry skrypt szuka sam.
function Usun($m, [string]$g, [string]$odpowiedz = "") {
    $bat = "$g\BepInEx\plugins\$($m.folder)\Odinstaluj.bat"
    Push-Location (Split-Path -Parent $bat)
    if ($odpowiedz) { $t = $odpowiedz | cmd /c "`"$bat`" -NoPause" 2>&1 | Out-String } else { $t = cmd /c "`"$bat`" -NoPause -RemoveBepInEx" 2>&1 | Out-String }
    Pop-Location
    $t
}
# To, co powstaje po uruchomieniu gry z modami.
function Pograj([string]$g, $ktore) {
    foreach ($m in $ktore) { Zapisz "$g\BepInEx\config\$($m.id).cfg" "ustawienia" }
    if ($ktore -contains $boss) { Zapisz "$g\BepInEx\config\$($boss.id).rekordy.txt" "rekordy" }
    Zapisz "$g\BepInEx\config\pikselyt.silksong.menu.cfg" "menu"
    Zapisz "$g\BepInEx\config\BepInEx.cfg" "x"; Zapisz "$g\BepInEx\LogOutput.log" "x"; Zapisz "$g\BepInEx\cache\chainloader_typeloader.dat" "x"
}
function Jest($m, [string]$g) { (Test-Path "$g\BepInEx\plugins\$($m.folder)\$($m.folder).dll") -and (Test-Path "$g\BepInEx\config\$($m.id).cfg") }
function Slad($m, [string]$g) { (Test-Path "$g\BepInEx\plugins\$($m.folder)") -or (Test-Path "$g\BepInEx\config\$($m.id).*") }

try {
    Write-Host "== $Czesc"
    if ($Czesc -eq "samo") {
        $g = Gra "Samo"; $czysta = Stan $g
        $w = Zainstaluj $pl $g
        Sprawdz "spolszczenie się instaluje" ($w.Kod -eq 0 -and $w.Tekst -match "Gotowe")
        foreach ($f in "SilksongPL.dll", "PikselytMenu.dll", "spolszczenie.txt", "Odinstaluj.bat", "uninstall.ps1", "Aktualizuj.bat", "update.ps1") {
            Sprawdz "jest $f, taki sam jak w paczce" ((Suma "$g\BepInEx\plugins\SilksongPL\$f") -eq (Suma "$(Paczka $pl)\$f")) }
        Sprawdz "jest BepInEx" ((Test-Path "$g\winhttp.dll") -and (Test-Path "$g\BepInEx\core\BepInEx.dll"))
        Pograj $g @($pl)
        $w = Zainstaluj $pl $g
        Sprawdz "druga instalacja zostawia ustawienia" ($w.Kod -eq 0 -and (Jest $pl $g))
        [void](Usun $pl $g)
        Sprawdz "po odinstalowaniu gra jest co do pliku jak przed" ((Stan $g) -eq $czysta)
        Sprawdz "w folderze tymczasowym nic nie zostało" (-not (Get-ChildItem $env:TEMP -Filter "*uninstall*"))
    }
    elseif ($Czesc -eq "odpowiedz-nie") {
        $g = Gra "Nie"; $czysta = Stan $g
        [void](Zainstaluj $pl $g); Pograj $g @($pl)
        [void](Usun $pl $g "n")
        Sprawdz "odpowiedź N: mod znika, BepInEx zostaje" (-not (Slad $pl $g) -and (Test-Path "$g\winhttp.dll") -and (Test-Path "$g\BepInEx\core\BepInEx.dll"))
        [void](Zainstaluj $pl $g); Pograj $g @($pl)
        [void](Usun $pl $g "t")
        Sprawdz "ponowna instalacja i odpowiedź T: gra jak przed" ((Stan $g) -eq $czysta)
    }
    elseif ($Czesc -like "pl-*") {
        $kolej = if ($Czesc -eq "pl-pierwsze") { $pl, $stats, $qol, $boss } else { $boss, $qol, $stats, $pl }
        $g = Gra $Czesc; $czysta = Stan $g
        foreach ($m in $kolej) { $w = Zainstaluj $m $g; Sprawdz "$($m.folder) się instaluje" ($w.Kod -eq 0) }
        Pograj $g $kolej
        for ($i = 0; $i -lt 4; $i++) {
            [void](Usun $kolej[$i] $g)
            $reszta = @($kolej | Select-Object -Skip ($i + 1))
            if ($reszta) { Sprawdz "bez $($kolej[$i].folder): po nim ani śladu, pozostałe $($reszta.Count), menu i BepInEx całe" (-not (Slad $kolej[$i] $g) -and -not ($reszta | Where-Object { -not (Jest $_ $g) }) -and (Test-Path "$g\BepInEx\config\pikselyt.silksong.menu.cfg") -and (Test-Path "$g\winhttp.dll")) }
        }
        Sprawdz "po ostatnim modzie gra jest co do pliku jak przed" ((Stan $g) -eq $czysta)
    }
    elseif ($Czesc -eq "cudze") {
        $g = Gra "Cudze"
        Zapisz "$g\winhttp.dll" "cudzy"; Zapisz "$g\BepInEx\core\BepInEx.dll" "cudzy"; Zapisz "$g\BepInEx\plugins\Cudzy.dll" "cudzy"; Zapisz "$g\BepInEx\config\cudzy.cfg" "cudzy"
        $przed = Stan $g
        [void](Zainstaluj $pl $g)
        Zapisz "$g\BepInEx\config\$($pl.id).cfg" "x"; Zapisz "$g\BepInEx\config\pikselyt.silksong.menu.cfg" "x"
        [void](Usun $pl $g)
        Sprawdz "cudzy BepInEx, mod i ustawienia nietknięte" ((Stan $g) -eq $przed)
    }
    elseif ($Czesc -eq "poprzednia") {
        if (-not $Poprzednia) { Write-Host "  pominięte, brak -Poprzednia" }
        else {
            $g = Gra "Poprzednia"; $czysta = Stan $g
            [IO.Compression.ZipFile]::ExtractToDirectory($Poprzednia, "$praca\stara"); Podmien "$praca\stara"
            $w = Uruchom (Get-ChildItem "$praca\stara" -Recurse -Filter install.ps1 | Select-Object -First 1).FullName @("-GameDir", $g)
            Sprawdz "poprzednie wydanie się instaluje" ($w.Kod -eq 0)
            Zapisz "$g\BepInEx\config\$($pl.id).cfg" "moje"
            $w = Zainstaluj $pl $g
            Sprawdz "nowe wchodzi na stare, ustawienia zostają" ($w.Kod -eq 0 -and (Suma "$g\BepInEx\plugins\SilksongPL\SilksongPL.dll") -eq (Suma "$(Paczka $pl)\SilksongPL.dll") -and [IO.File]::ReadAllText("$g\BepInEx\config\$($pl.id).cfg") -eq "moje")
            [void](Usun $pl $g)
            Sprawdz "po odinstalowaniu gra jest jak przed" ((Stan $g) -eq $czysta)
        }
    }
    elseif ($Czesc -eq "odmowy") {
        $g = Gra "Winhttp"; Zapisz "$g\winhttp.dll" "cudzy"; $przed = Stan $g
        $w = Zainstaluj $pl $g
        Sprawdz "cudzy winhttp.dll: odmowa bez zmian" ($w.Kod -eq 1 -and (Stan $g) -eq $przed)
        $w = Zainstaluj $pl "$praca\tmp"
        Sprawdz "zły folder: odmowa" ($w.Kod -eq 1)
        $g = Gra "Uszkodzone"; $przed = Stan $g
        $zip = Get-ChildItem (Paczka $pl) -Filter "BepInEx*.zip"; Zapisz $zip.FullName "to nie archiwum"
        $w = Zainstaluj $pl $g
        Sprawdz "uszkodzone archiwum BepInEx: odmowa bez zmian" ($w.Kod -eq 1 -and (Stan $g) -eq $przed)
        if (Get-Process -Name "Hollow Knight Silksong" -ErrorAction SilentlyContinue) {
            $g = Gra "Uruchomiona" "Hollow Knight Silksong"; $przed = Stan $g
            $w = Uruchom "$(Paczka $pl $false)\install.ps1" @("-GameDir", $g); $u = Uruchom "$(Paczka $pl $false)\uninstall.ps1" @("-GameDir", $g)
            Sprawdz "gra działa: instalacja i usuwanie odmawiają bez zmian" ($w.Kod -eq 1 -and $u.Kod -eq 1 -and $w.Tekst -match "uruchomiona" -and $u.Tekst -match "uruchomiona" -and (Stan $g) -eq $przed)
        } else { Write-Host "  pominięte: odmowa przy działającej grze (gra jest zamknięta)" }
    }
} finally { Remove-Item -LiteralPath $praca -Recurse -Force -ErrorAction SilentlyContinue }
if ($script:bledy) { exit 1 }
exit 0

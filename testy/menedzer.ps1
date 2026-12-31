# Test instalatora (silnik i okno) na atrapie gry. Nie dotyka prawdziwej gry ani internetu.
param([string]$Obrazy = "")   # folder na zrzuty okna
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$praca = Join-Path ([IO.Path]::GetTempPath()) ("silksong-mody-test-" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
$script:bledy = 0
$env:PIKSELYT_JEZYK = "pl"   # testy nie zależą od języka Windowsa
function Sprawdz([string]$co, $warunek) { if ($warunek) { Write-Host "  ok    $co" } else { Write-Host "  BŁĄD  $co" -ForegroundColor Red; $script:bledy++ } }
function Zapisz([string]$p, [string]$t) { New-Item -ItemType Directory -Force (Split-Path -Parent $p) | Out-Null; [IO.File]::WriteAllText($p, $t, (New-Object Text.UTF8Encoding $false)) }
function Suma([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower() }
function Zip([string]$dir, [string]$to) {
    New-Item -ItemType Directory -Force (Split-Path -Parent $to) | Out-Null
    $z = [IO.Compression.ZipFile]::Open($to, 'Create')
    foreach ($f in Get-ChildItem -LiteralPath $dir -Recurse -File) { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($z, $f.FullName, $f.FullName.Substring($dir.Length + 1).Replace('\', '/')) }
    $z.Dispose()
}
function Wydanie([string]$folder, [string]$wersja, [string]$obcy = "") {
    $d = Join-Path $praca "zrodla\$folder-$wersja"
    $p = "$d\BepInEx\plugins\$folder"
    Zapisz "$p\$folder.dll" "mod $wersja"; Zapisz "$p\PikselytMenu.dll" "menu"; Zapisz "$p\mod.json" "{`"wersja`":`"$wersja`"}"
    if ($obcy) { Zapisz "$d\$obcy" "x" }
    $z = "$praca\wydania\$folder\$folder-$wersja-sam-plugin.zip"
    Zip $d $z
    Zapisz "$praca\wydania\$folder\SHA256SUMS.txt" "$(Suma $z) *$folder-$wersja-sam-plugin.zip`n"
}
function Gra([string]$n) {
    $g = Join-Path $praca "Gry żółte\$n"
    Zapisz "$g\Hollow Knight Silksong.exe" "atrapa"; Zapisz "$g\Hollow Knight Silksong_Data\Managed\Assembly-CSharp.dll" "atrapa"
    return $g
}
function Uruchom([string]$g, [string[]]$a) {
    $script:wynik = (& powershell -NoProfile -ExecutionPolicy Bypass -File "$praca\inst\menedzer.ps1" -GameDir $g -Katalog "$praca\inst\mody.json" -Paczki "$praca\wydania" @a) -join "`n"
    $script:kod = $LASTEXITCODE
}
function Stan([string]$g) { (Get-ChildItem -LiteralPath $g -Recurse -File -Force | ForEach-Object { $_.FullName.Substring($g.Length) + "=" + (Suma $_.FullName) }) -join ";" }
try {
    New-Item -ItemType Directory -Force "$praca\inst" | Out-Null
    Copy-Item "$root\instalator\*" "$praca\inst"
    Zapisz "$praca\bep\BepInEx\core\BepInEx.dll" "bep"; Zapisz "$praca\bep\winhttp.dll" "x"
    Zip "$praca\bep" "$praca\inst\bep.zip"
    $k = [IO.File]::ReadAllText("$root\docs\mody.json") | ConvertFrom-Json
    $k.bepinex.plik = "bep.zip"; $k.bepinex.sha256 = Suma "$praca\inst\bep.zip"
    Zapisz "$praca\inst\mody.json" ($k | ConvertTo-Json -Depth 6)
    $pl, $st = "SilksongPL", "SilksongStatystyki"

    $g = Gra "A"; $czysta = Stan $g
    Uruchom $g "-Lista"
    Sprawdz "bez wydań lista działa i mówi, że ich brak" ($kod -eq 0 -and $wynik -match "Statystyki \| w grze: brak \| wydanie: brak")
    Uruchom $g "-Zainstaluj", $pl
    Sprawdz "mod bez wydania: odmowa i gra nietknięta" ($kod -eq 1 -and $wynik -match "nie ma jeszcze" -and (Stan $g) -eq $czysta)
    Wydanie $pl "2.1.0"; Wydanie $st "0.2.0"
    Uruchom $g "-Zainstaluj", "$pl,$st"
    Sprawdz "dwa mody naraz razem z BepInEx" ($kod -eq 0 -and (Test-Path "$g\BepInEx\plugins\$pl\$pl.dll") -and (Test-Path "$g\BepInEx\plugins\$st\$st.dll") -and (Test-Path "$g\winhttp.dll"))
    foreach ($c in "pikselyt.silksong.pl", "pikselyt.silksong.stats", "pikselyt.silksong.menu") { Zapisz "$g\BepInEx\config\$c.cfg" "ustawienia" }
    Wydanie $pl "2.10.0"
    Uruchom $g "-Lista"
    Sprawdz "widzi nowszą wersję (2.10 > 2.1)" ($wynik -match "Spolszczenie \| w grze: 2.1.0 \| wydanie: 2.10.0")
    Uruchom $g "-Zainstaluj", $pl
    Sprawdz "aktualizacja zachowuje ustawienia" ($kod -eq 0 -and (Get-Content "$g\BepInEx\plugins\$pl\$pl.dll") -eq "mod 2.10.0" -and (Test-Path "$g\BepInEx\config\pikselyt.silksong.pl.cfg"))
    Uruchom $g "-Usun", $pl
    Sprawdz "usunięcie jednego zostawia drugi, menu i BepInEx" ($kod -eq 0 -and -not (Test-Path "$g\BepInEx\plugins\$pl") -and (Test-Path "$g\BepInEx\plugins\$st\$st.dll") -and (Test-Path "$g\BepInEx\config\pikselyt.silksong.menu.cfg") -and -not (Test-Path "$g\BepInEx\config\pikselyt.silksong.pl.cfg"))
    Uruchom $g "-Usun", $st
    Sprawdz "po ostatnim modzie gra jest jak na początku" ($kod -eq 0 -and (Stan $g) -eq $czysta)

    $g = Gra "B"
    Zapisz "$g\BepInEx\core\BepInEx.dll" "cudzy"; Zapisz "$g\BepInEx\plugins\Obcy\Obcy.dll" "obcy"; $przed = Stan $g
    Uruchom $g "-Zainstaluj", "$pl,$st"; Uruchom $g "-Usun", "$pl,$st"
    Sprawdz "cudzy BepInEx i cudze mody zostają nietknięte" ($kod -eq 0 -and (Stan $g) -eq $przed)

    Zapisz "$praca\wydania\$st\SHA256SUMS.txt" "0000 *$st-0.2.0-sam-plugin.zip"
    Uruchom $g "-Zainstaluj", "$pl,$st"
    Sprawdz "zła suma jednego moda: nie instaluje żadnego" ($kod -eq 1 -and $wynik -match "Suma kontrolna" -and (Stan $g) -eq $przed)
    Wydanie $st "0.3.0" "obcy-plik.dll"
    Uruchom $g "-Zainstaluj", $st
    Sprawdz "paczka z plikiem poza folderem moda: odmowa" ($kod -eq 1 -and -not (Test-Path "$g\obcy-plik.dll") -and (Stan $g) -eq $przed)
    Wydanie $st "0.4.0"
    $g = Gra "C"; $czysta = Stan $g
    function Okno([string]$nazwa, [string]$zaznacz, [string[]]$reszta = @("-Kliknij")) {
        $plik = "$praca\$nazwa.png"
        & powershell -NoProfile -STA -ExecutionPolicy Bypass -File "$praca\inst\okno.ps1" -GameDir $g -Katalog "$praca\inst\mody.json" -Paczki "$praca\wydania" -Zrzut $plik -Zaznacz $zaznacz @reszta | Out-Null
        $script:okno = [IO.File]::ReadAllText("$plik.txt")
        if ($Obrazy) { New-Item -ItemType Directory -Force $Obrazy | Out-Null; Copy-Item $plik $Obrazy }
    }
    Okno "1-instalacja" "$pl,$st"
    Sprawdz "okno: instaluje zaznaczone ($okno)" ((Test-Path "$g\BepInEx\plugins\$pl\$pl.dll") -and (Test-Path "$g\BepInEx\plugins\$st\$st.dll") -and $okno -match "^Nic do zmiany\|False\|Gotowe")
    Wydanie $st "0.5.0"
    Okno "2-aktualizacja-i-usuniecie" $st
    Sprawdz "okno: aktualizuje jeden i usuwa drugi" ((Get-Content "$g\BepInEx\plugins\$st\$st.dll") -eq "mod 0.5.0" -and -not (Test-Path "$g\BepInEx\plugins\$pl"))
    Okno "3-usuniecie" "nic"
    Sprawdz "okno: po odznaczeniu wszystkiego gra jest jak na początku" ((Stan $g) -eq $czysta)
    Okno "4-przelaczone-na-angielski" $st @("-Przelacz", "en")
    Sprawdz "okno: przełączone na angielski zachowuje zaznaczenie ($okno)" ($okno -eq "Install 1 mod|True|")
    $env:PIKSELYT_JEZYK = "en"
    Okno "5-angielski" "$pl,$st"
    Sprawdz "okno po angielsku: instaluje ($okno)" ($okno -match "^Nothing to change\|False\|Done\. Start the game" -and (Test-Path "$g\BepInEx\plugins\$st\$st.dll"))
    Wydanie $st "0.6.0"
    Okno "6-angielski-aktualizacja" "$pl,$st" @()
    Sprawdz "okno po angielsku: aktualizacja ($okno)" ($okno -eq "Update 1 mod|True|")
    Okno "7-przelaczone-na-polski" "$pl,$st" @("-Przelacz", "pl")
    Sprawdz "okno: przełączone na polski ($okno)" ($okno -eq "Zaktualizuj 1 mod|True|")
    Uruchom $g "-Usun", "$pl,$st"
    Sprawdz "silnik po angielsku" ($kod -eq 0 -and $wynik -match "Removing: Stats" -and $wynik -match "Done\." -and (Stan $g) -eq $czysta)
    $env:PIKSELYT_JEZYK = "pl"
    $k.mody[0].repo = "KtosInny/mod"; Zapisz "$praca\inst\mody.json" ($k | ConvertTo-Json -Depth 6)
    Uruchom $g "-Lista"
    Sprawdz "katalog z cudzym repo: odmowa" ($kod -eq 1 -and $wynik -match "błędny wpis")
} finally { $env:PIKSELYT_JEZYK = ""; if (Test-Path -LiteralPath $praca) { Remove-Item -LiteralPath $praca -Recurse -Force } }
if ($script:bledy) { Write-Host "Błędów: $script:bledy" -ForegroundColor Red; exit 1 }
Write-Host "Wszystko działa." -ForegroundColor Green

# Test instalatora (silnik i okno) na atrapie gry i serwerze na tym komputerze. Nie dotyka prawdziwej gry ani internetu.
# Atrapa ma inną nazwę pliku .exe niż gra, więc test działa także wtedy, gdy ktoś akurat gra.
param([string]$Obrazy = "")   # folder na zrzuty okna
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch { }
Add-Type -AssemblyName System.IO.Compression.FileSystem
$praca = Join-Path ([IO.Path]::GetTempPath()) ("silksong-mods-hub-test-" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
$script:bledy = 0
$exeGry = "Atrapa Silksonga"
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
    Zapisz "$g\$exeGry.exe" "atrapa"; Zapisz "$g\Hollow Knight Silksong_Data\Managed\Assembly-CSharp.dll" "atrapa"
    return $g
}
function Uruchom([string]$g, [string[]]$a) {
    $script:wynik = (& powershell -NoProfile -ExecutionPolicy Bypass -File "$praca\inst\menedzer.ps1" -GameDir $g -Katalog "$praca\inst\mody.json" -Paczki "$praca\wydania" @a) -join "`n"
    $script:kod = $LASTEXITCODE
}
# Tak jak u gracza: katalog i wydania przez HTTP. Katalog dołączony do instalatora leży w folderze inst.
function UruchomHttp([string]$g, [string]$adres, [string[]]$a) {
    $script:wynik = (& powershell -NoProfile -ExecutionPolicy Bypass -File "$praca\inst\menedzer.ps1" -GameDir $g -Serwer $adres @a) -join "`n"
    $script:kod = $LASTEXITCODE
}
function WydanieHttp([string]$repo, [string]$folder) {
    $d = "$praca\www\PikselYT\$repo\releases\latest\download"
    New-Item -ItemType Directory -Force $d | Out-Null
    Copy-Item "$praca\wydania\$folder\*" $d -Force
}
function Stan([string]$g) { (Get-ChildItem -LiteralPath $g -Recurse -File -Force | ForEach-Object { $_.FullName.Substring($g.Length) + "=" + (Suma $_.FullName) }) -join ";" }
# Stop-Job potrafi czekać bez końca, bo serwer stoi na oczekiwaniu na żądanie. Dlatego sam dostaje żądanie zakończenia.
function ZamknijSerwer {
    try { Invoke-WebRequest "$script:adres/koniec" -UseBasicParsing -TimeoutSec 5 | Out-Null } catch { }
    Wait-Job $script:serwer -Timeout 10 | Out-Null
    Remove-Job $script:serwer -Force; $script:serwer = $null
}

try {
    New-Item -ItemType Directory -Force "$praca\inst" | Out-Null
    Copy-Item "$root\instalator\*" "$praca\inst"
    Zapisz "$praca\bep\BepInEx\core\BepInEx.dll" "bep"; Zapisz "$praca\bep\winhttp.dll" "x"
    Zip "$praca\bep" "$praca\inst\bep.zip"
    $k = [IO.File]::ReadAllText("$root\docs\mody.json") | ConvertFrom-Json
    $k.bepinex.plik = "bep.zip"; $k.bepinex.sha256 = Suma "$praca\inst\bep.zip"; $k.gra.exe = $exeGry
    Zapisz "$praca\inst\mody.json" ($k | ConvertTo-Json -Depth 6)
    $pl, $st, $qol, $boss = "SilksongPL", "SilksongStats", "SilksongQol", "SilksongBosses"
    # stan testu nie zależy od tego, co jest już wydane: walki zawsze są zapowiedzią
    foreach ($m in $k.mody) { $m.PSObject.Properties.Remove("zapowiedz"); if ($m.folder -eq $boss) { $m | Add-Member zapowiedz $true } }
    Zapisz "$praca\inst\mody.json" ($k | ConvertTo-Json -Depth 6)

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

    $gp = Gra "Patcher"
    Uruchom $gp "-Zainstaluj", $st; Zapisz "$gp\BepInEx\patchers\Obcy.dll" "obcy"; Uruchom $gp "-Usun", $st
    Sprawdz "cudzy plik w patchers zostaje razem z BepInEx" ($kod -eq 0 -and -not (Test-Path "$gp\BepInEx\plugins\$st") -and (Test-Path "$gp\BepInEx\patchers\Obcy.dll") -and (Test-Path "$gp\winhttp.dll"))

    Zapisz "$praca\wydania\$st\SHA256SUMS.txt" "$("0" * 64) *$st-0.2.0-sam-plugin.zip"
    Uruchom $g "-Zainstaluj", "$pl,$st"
    Sprawdz "zła suma jednego moda: nie instaluje żadnego" ($kod -eq 1 -and $wynik -match "Suma kontrolna" -and (Stan $g) -eq $przed)
    Wydanie $st "0.3.0" "obcy-plik.dll"
    Uruchom $g "-Zainstaluj", $st
    Sprawdz "paczka z plikiem poza folderem moda: odmowa" ($kod -eq 1 -and -not (Test-Path "$g\obcy-plik.dll") -and (Stan $g) -eq $przed)
    Wydanie $st "0.4.0"

    # zapowiedź
    $g = Gra "Zapowiedz"; $czysta = Stan $g
    Wydanie $boss "0.1.0"
    Uruchom $g "-Lista"
    Sprawdz "zapowiedź jest na końcu listy i bez błędu" ($kod -eq 0 -and $wynik -match "Walki z bossami \| w grze: brak \| wydanie: w przygotowaniu\nGotowe")
    Uruchom $g "-Zainstaluj", $boss
    Sprawdz "zapowiedzi nie da się zainstalować" ($kod -eq 1 -and $wynik -match "nie ma jeszcze" -and (Stan $g) -eq $czysta)
    Zapisz "$g\BepInEx\plugins\$boss\$boss.dll" "x"; Zapisz "$g\BepInEx\config\pikselyt.silksong.bosses.rekordy.txt" "x"; Zapisz "$g\BepInEx\config\inny.cfg" "x"
    Uruchom $g "-Usun", $boss
    Sprawdz "usuwa też inne pliki moda z config, cudze zostawia" ($kod -eq 0 -and -not (Test-Path "$g\BepInEx\config\pikselyt.silksong.bosses.rekordy.txt") -and (Test-Path "$g\BepInEx\config\inny.cfg"))

    # gra uruchomiona: prawdziwy proces o nazwie atrapy
    $g = Gra "Uruchomiona"
    Zapisz "$praca\gra.cs" "class G { static void Main() { System.Threading.Thread.Sleep(120000); } }"
    & "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe "/out:$g\$exeGry.exe" "$praca\gra.cs" | Out-Null
    $czysta = Stan $g
    $proces = Start-Process "$g\$exeGry.exe" -PassThru
    Uruchom $g "-Zainstaluj", $st
    Sprawdz "gra uruchomiona: odmowa i gra nietknięta" ($kod -eq 1 -and $wynik -match "Gra jest uruchomiona" -and (Stan $g) -eq $czysta)
    function Okno([string]$nazwa, [string]$zaznacz, [string[]]$reszta = @("-Kliknij"), [string]$adres = "") {
        $plik = "$praca\$nazwa.png"
        $zrodlo = if ($adres) { @("-Serwer", $adres) } else { @("-Katalog", "$praca\inst\mody.json", "-Paczki", "$praca\wydania") }
        $pola = @(if ($g) { "-GameDir"; $g }; if ($zaznacz) { "-Zaznacz"; $zaznacz })   # pusty parametr psuje wywołanie
        & powershell -NoProfile -STA -ExecutionPolicy Bypass -File "$praca\inst\okno.ps1" -Zrzut $plik @pola @zrodlo @reszta | Out-Null
        $script:okno = [IO.File]::ReadAllText("$plik.txt")
        if ($Obrazy) { New-Item -ItemType Directory -Force $Obrazy | Out-Null; Copy-Item $plik $Obrazy }
    }
    Okno "8-gra-uruchomiona" "$st"
    Sprawdz "okno: gra uruchomiona, zaznaczenie zostaje ($okno)" ($okno -match "^Zainstaluj 1 mod\|True\|Gra jest uruchomiona" -and (Stan $g) -eq $czysta)
    $proces.Kill(); $proces.WaitForExit()
    $g = Gra "C"; $czysta = Stan $g
    Okno "0-pierwsze-otwarcie" "" @()
    Sprawdz "okno: na początku prosi o zaznaczenie ($okno)" ($okno -eq "Zaznacz mod|False|")
    Okno "0-zapowiedz" $boss
    Sprawdz "okno: zapowiedzi nie da się zaznaczyć ($okno)" ($okno -eq "Zaznacz mod|False|" -and (Stan $g) -eq $czysta)
    Okno "0-maly-ekran" "$pl,$st" @("-Ekran", "560")
    Sprawdz "okno: na małym ekranie działa ($okno)" ($okno -eq "Zainstaluj 2 mody|True|")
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

    # nie znaleziono gry
    $dobra = $g; $g = ""
    Okno "9-bez-gry" $st @()
    Sprawdz "okno: bez gry przycisk prosi o folder ($okno)" ($okno -eq "Wskaż folder gry|True|")
    Uruchom "$praca\bep" "-Lista"
    Sprawdz "silnik: podany folder bez gry" ($kod -eq 1 -and $wynik -match "nie wygląda na folder gry")
    $g = $dobra

    # przez HTTP, jak u gracza: Statystyki mają wydanie, spolszczenie zły plik, Wygoda błąd serwera, walki to zapowiedź
    $gniazdo = New-Object Net.Sockets.TcpListener ([Net.IPAddress]::Loopback), 0
    $gniazdo.Start(); $port = $gniazdo.LocalEndpoint.Port; $gniazdo.Stop()
    $adres = "http://localhost:$port"
    New-Item -ItemType Directory -Force "$praca\www" | Out-Null
    WydanieHttp "silksong-stats" $st; WydanieHttp "silksong-po-polsku" $pl
    $zle = Get-ChildItem "$praca\www\PikselYT\silksong-po-polsku" -Recurse -Filter "*-2.10.0-*.zip"
    [IO.File]::WriteAllText($zle.FullName, "ucięty plik")
    $serwer = Start-Job -ArgumentList $adres, "$praca\www" -ScriptBlock {
        param($adres, $www)
        $h = New-Object Net.HttpListener; $h.Prefixes.Add("$adres/"); $h.Start()
        while ($true) {
            $c = $h.GetContext(); if ($c.Request.Url.LocalPath -eq "/koniec") { $c.Response.Close(); $h.Stop(); return }; $p = $www + $c.Request.Url.LocalPath.Replace("/", "\")
            if ($p -match "silksong-qol") { $c.Response.StatusCode = 503 }
            elseif (Test-Path -LiteralPath $p -PathType Leaf) { $b = [IO.File]::ReadAllBytes($p); $c.Response.OutputStream.Write($b, 0, $b.Length) }
            else { $c.Response.StatusCode = 404 }
            $c.Response.Close()
        }
    }
    foreach ($i in 1..40) { try { Invoke-WebRequest "$adres/gotowy" -UseBasicParsing | Out-Null } catch { if ($_.Exception.Response) { break } }; Start-Sleep -Milliseconds 250 }
    UruchomHttp $g $adres "-Lista"
    Sprawdz "HTTP: bez katalogu na stronie działa dołączony, a błąd jednego moda nie psuje listy" ($kod -eq 0 -and $wynik -match "Statystyki \| w grze: brak \| wydanie: 0\.6\.0" -and $wynik -match "Wygoda \| w grze: brak \| wydanie: nie udało")
    UruchomHttp $g $adres "-Zainstaluj", $st
    Sprawdz "HTTP: pobiera i instaluje" ($kod -eq 0 -and (Get-Content "$g\BepInEx\plugins\$st\$st.dll") -eq "mod 0.6.0")
    UruchomHttp $g $adres "-Usun", $st
    UruchomHttp $g $adres "-Zainstaluj", "$st,$pl"
    Sprawdz "HTTP: uszkodzone pobieranie jednego moda, gra nietknięta" ($kod -eq 1 -and $wynik -match "Suma kontrolna moda 'Spolszczenie'" -and (Stan $g) -eq $czysta)
    Okno "10-zla-suma" "$pl,$st" @("-Kliknij") $adres
    Sprawdz "okno: zła suma, zaznaczenie zostaje ($okno)" ($okno -match "^Zainstaluj 2 mody\|True\|Suma kontrolna" -and (Stan $g) -eq $czysta)
    Okno "11-blad-serwera" $st @("-Kliknij") $adres
    Sprawdz "okno: błąd serwera przy jednym modzie, drugi się instaluje ($okno)" ($okno -match "\|Gotowe" -and (Test-Path "$g\BepInEx\plugins\$st\$st.dll"))
    Zapisz "$praca\www\mody.json" '{"wersja":1,"mody":[{"id":"pikselyt.silksong.stats","nazwa":"Nowa nazwa ze strony","folder":"SilksongStats","repo":"PikselYT/silksong-stats"}]}'
    UruchomHttp $g $adres "-Lista"
    Sprawdz "HTTP: lista modów ze strony zastępuje dołączoną" ($kod -eq 0 -and $wynik -match "Nowa nazwa ze strony" -and $wynik -notmatch "Spolszczenie")
    Zapisz "$praca\www\mody.json" "<html>logowanie do hotelowego wifi</html>"
    UruchomHttp $g $adres "-Lista"
    Sprawdz "HTTP: śmieci zamiast katalogu, działa dołączony" ($kod -eq 0 -and $wynik -match "Spolszczenie")
    ZamknijSerwer

    # bez internetu: pod tym adresem nikt już nie odpowiada
    UruchomHttp $g $adres "-Zainstaluj", $pl
    Sprawdz "bez internetu: zrozumiała odmowa" ($kod -eq 1 -and $wynik -match "Brak połączenia z GitHubem")
    Okno "12-bez-internetu" $st @() $adres
    Sprawdz "okno bez internetu: mówi dlaczego i daje sprawdzić ponownie ($okno)" ($okno -match "^Sprawdź ponownie\|True\|Brak połączenia")
    $env:PIKSELYT_JEZYK = "en"
    Okno "13-bez-internetu-angielski-usuwanie" "nic" @("-Kliknij") $adres
    Sprawdz "okno bez internetu: usuwanie działa ($okno)" ($okno -match "Done\. Removed" -and (Stan $g) -eq $czysta)
    $env:PIKSELYT_JEZYK = "pl"

    $k.mody[0].repo = "KtosInny/mod"; Zapisz "$praca\inst\mody.json" ($k | ConvertTo-Json -Depth 6)
    Uruchom $g "-Lista"
    Sprawdz "katalog z cudzym repo: odmowa" ($kod -eq 1 -and $wynik -match "błędny wpis")
} catch { Write-Host "  BŁĄD  test przerwany: $_" -ForegroundColor Red; $script:bledy++ } finally {
    if ($serwer) { ZamknijSerwer }
    if ($proces -and -not $proces.HasExited) { $proces.Kill(); $proces.WaitForExit() }
    $env:PIKSELYT_JEZYK = ""; if (Test-Path -LiteralPath $praca) { Remove-Item -LiteralPath $praca -Recurse -Force }
}
if ($script:bledy) { Write-Host "Błędów: $script:bledy" -ForegroundColor Red; exit 1 }
Write-Host "Wszystko działa." -ForegroundColor Green

# Silnik instalatora modów: czyta katalog, sprawdza wydania, instaluje, aktualizuje i usuwa mody.
# Okno (okno.ps1) woła te same funkcje. Bez okna:
#   menedzer.ps1 -Lista | -Zainstaluj id,id | -Usun id  [-GameDir "D:\Gry\..."]
param(
    [string]$GameDir = "",
    [string]$Zainstaluj = "", [string]$Usun = "", [switch]$Lista,
    [string]$Katalog = "",   # katalog z dysku zamiast ze strony (testy)
    [string]$Paczki = "",    # wydania z folderu na dysku zamiast z GitHuba (testy)
    [string]$Serwer = "",    # adres zamiast GitHuba i strony (testy)
    [switch]$TylkoFunkcje
)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$NoPause = $true
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $Here "wspolne.ps1")
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$Agent = @{ "User-Agent" = "silksong-mods-hub" }
$KatalogAdres = if ($Serwer) { "$Serwer/mody.json" } else { "https://pikselyt.github.io/silksong-mods-hub/mody.json" }
$WydaniaAdres = if ($Serwer) { $Serwer } else { "https://github.com" }

# Zastępuje wersję z wspolne.ps1: błąd ma wrócić do okna, a nie zamknąć program.
function Fail([string]$msg) { throw $msg }

# Tekst moda z katalogu w wybranym języku. Bez tłumaczenia zostaje polski.
function Get-Text($m, [string]$pole) { if (-not $Polski -and $m.en -and $m.en.$pole) { $m.en.$pole } else { $m.$pole } }
# Kolejność: najpierw mody dla gracza tego języka, potem dla innego (np. spolszczenie w angielskim oknie), na końcu zapowiedzi.
function Get-Mods {
    $moj = if ($Polski) { "pl" } else { "en" }
    $wydane = @($Mod.mody | Where-Object { -not $_.zapowiedz })
    @($wydane | Where-Object { -not $_.jezyk -or $_.jezyk -eq $moj }) + @($wydane | Where-Object { $_.jezyk -and $_.jezyk -ne $moj }) + @($Mod.mody | Where-Object { $_.zapowiedz })
}

# Nazwy z katalogu trafiają do ścieżek i adresów, więc przechodzą tylko w znanej postaci.
function Assert-Catalog($k) {
    if ($k.wersja -ne 1) { throw (T "Katalog modów jest nowszy niż ten instalator. Pobierz nowy instalator ze strony." "The mod list is newer than this installer. Download the new installer from the website.") }
    foreach ($m in $k.mody) {
        if ($m.id -notmatch '^[a-z0-9_.-]+$' -or $m.folder -notmatch '^[A-Za-z0-9_-]+$' -or $m.repo -notmatch '^PikselYT/[A-Za-z0-9_.-]+$') { throw (T "Katalog modów ma błędny wpis: $($m.nazwa)" "The mod list has an invalid entry: $($m.nazwa)") }
    }
    return $k
}

# Pobiera tekst albo plik. Kod 0 to brak połączenia, inny niż 200 to odmowa serwera.
# Chwilowe zerwanie połączenia zdarza się na GitHubie naprawdę, więc szybka porażka dostaje drugą próbę.
function Get-Web([string]$url, [string]$to = "") {
    foreach ($proba in 1, 2) {
        $czas = [Diagnostics.Stopwatch]::StartNew()
        try {
            if ($to) { Invoke-WebRequest -Uri $url -OutFile $to -UseBasicParsing -Headers $Agent -TimeoutSec 60; return @{ Kod = 200 } }
            $r = Invoke-WebRequest -Uri $url -UseBasicParsing -Headers $Agent -TimeoutSec 10
            return @{ Kod = 200; Tekst = [Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()) }
        } catch {
            $r = $_.Exception.Response
            # niezamknięta odpowiedź blokuje jedno z dwóch połączeń do serwera
            if ($r) { $kod = [int]$r.StatusCode; $r.Close(); return @{ Kod = $kod } }
        }
        if ($proba -eq 2 -or $czas.Elapsed.TotalSeconds -gt 5) { return @{ Kod = 0 } }
        Start-Sleep -Milliseconds 800
    }
}
function Get-WebError([int]$kod) {
    if ($kod) { (T "GitHub odpowiedział błędem $kod. Spróbuj za kilka minut." "GitHub returned error $kod. Try again in a few minutes.") }
    else { (T "Brak połączenia z GitHubem. Sprawdź internet i spróbuj ponownie." "Could not connect to GitHub. Check your internet connection and try again.") }
}

function Get-Catalog {
    $local = if ($Katalog) { $Katalog } else { Join-Path $Here "mody.json" }
    $bundled = Assert-Catalog ([IO.File]::ReadAllText($local, [Text.Encoding]::UTF8) | ConvertFrom-Json)
    if ($Katalog) { return $bundled }
    $web = Get-Web $KatalogAdres
    $online = if ($web.Kod -eq 200) { try { $web.Tekst | ConvertFrom-Json } catch { $null } }
    if (-not $online -or -not $online.mody) { return $bundled }   # strona nie odpowiada: wystarczy lista dołączona do instalatora
    # Ze strony bierzemy tylko listę modów. Dane gry i sumę BepInEx ma dołączony plik.
    [void](Assert-Catalog $online)
    $bundled.mody = $online.mody
    return $bundled
}

function Get-InstalledVersion([string]$game, $m) {
    $dir = Join-Path $game "BepInEx\plugins\$($m.folder)"
    $dll = Join-Path $dir "$($m.folder).dll"
    if (-not (Test-Path -LiteralPath $dll)) { return $null }
    try { if (Test-Path -LiteralPath (Join-Path $dir "mod.json")) { return [version](Read-Mod $dir).wersja } } catch { }
    try { return [version](([Diagnostics.FileVersionInfo]::GetVersionInfo($dll).ProductVersion -split '[+-]')[0]) } catch { return [version]"0.0" }
}

# Zwraca najnowsze wydanie, $null (mod nie ma publicznego wydania) albo obiekt z polem Blad, gdy nie da się sprawdzić.
# Wersję i sumę podaje SHA256SUMS.txt z wydania. Nie pytamy api.github.com: tam jest limit 60 zapytań na godzinę z jednego adresu.
$script:Wydania = @{}
function Get-Release($m) {
    if ($m.zapowiedz) { return $null }
    if ($script:Wydania.ContainsKey($m.id)) { return $script:Wydania[$m.id] }
    if ($Paczki) {
        $adres = Join-Path $Paczki $m.folder
        $sumy = Join-Path $adres "SHA256SUMS.txt"
        $web = if (Test-Path -LiteralPath $sumy) { @{ Kod = 200; Tekst = [IO.File]::ReadAllText($sumy) } } else { @{ Kod = 404 } }
    } else {
        $adres = "$WydaniaAdres/$($m.repo)/releases/latest/download"
        $web = Get-Web "$adres/SHA256SUMS.txt"
    }
    if ($web.Kod -notin 200, 404) { return [pscustomobject]@{ Wersja = $null; Blad = $web.Kod } }
    $wzor = '(?m)^([0-9a-f]{64}) \*(' + [regex]::Escape($m.folder) + '-(\d+(?:\.\d+){1,3})-sam-plugin\.zip)\r?$'
    $wynik = [regex]::Matches([string]$web.Tekst, $wzor) | ForEach-Object {
        [pscustomobject]@{ Wersja = [version]$_.Groups[3].Value; Plik = $_.Groups[2].Value; Suma = $_.Groups[1].Value; Adres = $adres; Blad = $null }
    } | Sort-Object Wersja | Select-Object -Last 1
    $script:Wydania[$m.id] = $wynik
    return $wynik
}

function Get-Package($r, [string]$dir) {
    $to = Join-Path $dir $r.Plik
    if ($Paczki) { Copy-Item -LiteralPath (Join-Path $r.Adres $r.Plik) $to; return $to }
    $web = Get-Web "$($r.Adres)/$($r.Plik)" $to
    if ($web.Kod -ne 200) { throw (Get-WebError $web.Kod) }
    return $to
}

function Install-BepInEx([string]$game) {
    if (Test-Path -LiteralPath (Join-Path $game "BepInEx\core\BepInEx.dll")) { return }
    if (Test-Path -LiteralPath (Join-Path $game "winhttp.dll")) { throw (T "W folderze gry jest winhttp.dll z innego programu do modów. Usuń go albo zainstaluj BepInEx 5 ręcznie." "The game folder contains winhttp.dll from another mod loader. Remove it or install BepInEx 5 manually.") }
    $zip = Join-Path $Here $Mod.bepinex.plik
    if (-not (Test-Path -LiteralPath $zip) -or (Get-Sha256 $zip) -ne $Mod.bepinex.sha256) { throw (T "Archiwum BepInEx jest uszkodzone. Pobierz instalator jeszcze raz." "The BepInEx archive is damaged. Download the installer again.") }
    Expand-ZipOverwrite $zip $game
    # po tym odinstalowanie pozna, że może usunąć także BepInEx
    [IO.File]::WriteAllText((Join-Path $game "BepInEx\.installed_by_pikselyt"), "BepInEx $($Mod.bepinex.wersja)")
}

# Najpierw pobiera i sprawdza wszystkie paczki, dopiero potem rusza folder gry.
function Install-Mods([string]$game, $mods, [scriptblock]$say = { param($t) Write-Host $t }) {
    Assert-GameClosed
    if (Test-Path -LiteralPath (Join-Path $game "GameAssembly.dll")) { throw (T "Ta wersja gry używa IL2CPP, a mody działają tylko z wersją Mono." "This version of the game uses IL2CPP, and the mods only work with the Mono version.") }
    $work = Join-Path ([IO.Path]::GetTempPath()) ("silksong-mods-hub-" + [Guid]::NewGuid().ToString("N"))
    try {
        $ready = @(foreach ($m in $mods) {
            & $say "$(T "Pobieram" "Downloading"): $(Get-Text $m nazwa)"
            $r = Get-Release $m
            if ($r -and $null -ne $r.Blad) { throw (Get-WebError $r.Blad) }
            if (-not $r) { throw (T "Mod '$($m.nazwa)' nie ma jeszcze publicznego wydania." "'$(Get-Text $m nazwa)' has no public release yet.") }
            # Po nieudanym pobraniu następna próba ma od nowa sprawdzić wydanie, bo mogło się właśnie zmienić.
            $script:Wydania.Remove($m.id)
            $dir = Join-Path $work $m.folder
            New-Item -ItemType Directory -Force $dir | Out-Null
            $zip = Get-Package $r $dir
            if ((Get-Sha256 $zip) -ne $r.Suma) { throw (T "Suma kontrolna moda '$($m.nazwa)' się nie zgadza. Nic nie zostało zmienione, spróbuj ponownie." "The checksum of '$(Get-Text $m nazwa)' does not match. Nothing was changed, try again.") }
            $script:Wydania[$m.id] = $r
            [pscustomobject]@{ M = $m; Zip = $zip; Wersja = $r.Wersja }
        })
        Assert-GameClosed
        Install-BepInEx $game
        foreach ($x in $ready) {
            & $say "$(T "Instaluję" "Installing"): $(Get-Text $x.M nazwa) $($x.Wersja)"
            Expand-ZipOverwrite $x.Zip $game (Join-Path $game "BepInEx\plugins\$($x.M.folder)")
        }
    } catch [UnauthorizedAccessException] {
        throw (T "Windows nie pozwala zapisywać w folderze gry. Kliknij instalator prawym przyciskiem i wybierz 'Uruchom jako administrator'." "Windows does not allow writing to the game folder. Right-click the installer and choose 'Run as administrator'.")
    } finally { Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue }
}

# Usuwa mod i jego ustawienia. Wspólne menu i BepInEx (tylko wgrany przez nasz instalator) znikają z ostatnim modem.
function Remove-Mods([string]$game, $mods, [scriptblock]$say = { param($t) Write-Host $t }) {
    Assert-GameClosed
    $bep = Join-Path $game "BepInEx"
    $plugins = Join-Path $bep "plugins"
    try {
        foreach ($m in $mods) {
            & $say "$(T "Usuwam" "Removing"): $(Get-Text $m nazwa)"
            $p = Join-Path $plugins $m.folder
            if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force }
            # <id>.cfg to ustawienia, <id>.* to inne pliki moda, np. rekordy walk
            $config = Join-Path $bep "config"
            if (Test-Path -LiteralPath $config) { Get-ChildItem -LiteralPath $config -File -Force | Where-Object { $_.Name.StartsWith("$($m.id).", [StringComparison]::OrdinalIgnoreCase) } | Remove-Item -Force }
        }
        $menuCfg = Join-Path $bep "config\$($Mod.menu.id).cfg"
        $menu = (Test-Path -LiteralPath $plugins) -and (Get-ChildItem -LiteralPath $plugins -Recurse -Filter "PikselytMenu.dll" | Select-Object -First 1)
        if (-not $menu -and (Test-Path -LiteralPath $menuCfg)) { Remove-Item -LiteralPath $menuCfg -Force }
        # patchers to drugie miejsce, w którym BepInEx trzyma cudze mody
        $other = $plugins, (Join-Path $bep "patchers") | Where-Object { Test-Path -LiteralPath $_ } | Get-ChildItem -Force | Select-Object -First 1
        $ours = (Test-Path -LiteralPath $bep) -and (Get-ChildItem -LiteralPath $bep -Force -Filter ".installed_by_*" | Select-Object -First 1)
        if ($ours -and -not $other) {
            foreach ($i in 'winhttp.dll', 'doorstop_config.ini', '.doorstop_version', 'changelog.txt', 'BepInEx') {
                $p = Join-Path $game $i
                if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force }
            }
        }
    } catch [UnauthorizedAccessException] {
        throw (T "Windows nie pozwala usuwać plików z folderu gry. Kliknij instalator prawym przyciskiem i wybierz 'Uruchom jako administrator'." "Windows does not allow deleting files from the game folder. Right-click the installer and choose 'Run as administrator'.")
    }
}

function Select-Mods([string]$ids) {
    foreach ($id in $ids -split ',') {
        $m = $Mod.mody | Where-Object { $_.id -eq $id.Trim() -or $_.folder -eq $id.Trim() } | Select-Object -First 1
        if (-not $m) { throw (T "Nie ma takiego moda: $id" "No such mod: $id") }
        $m
    }
}

if ($TylkoFunkcje) { return }
try {
    $Mod = Get-Catalog   # wspolne.ps1 bierze z $Mod dane gry
    $game = Get-Game
    Write-Host (T "Folder gry: $game" "Game folder: $game")
    if ($Usun) { Remove-Mods $game @(Select-Mods $Usun) }
    if ($Zainstaluj) { Install-Mods $game @(Select-Mods $Zainstaluj) }
    if ($Lista -or -not ($Usun -or $Zainstaluj)) {
        foreach ($m in Get-Mods) {
            $i = Get-InstalledVersion $game $m; $r = Get-Release $m
            $w = if ($m.zapowiedz) { T "w przygotowaniu" "coming soon" } elseif (-not $r) { T "brak" "none" } elseif ($null -ne $r.Blad) { T "nie udało się sprawdzić" "could not check" } else { $r.Wersja }
            Write-Host ((T "{0} | w grze: {1} | wydanie: {2}" "{0} | installed: {1} | release: {2}") -f (Get-Text $m nazwa), $(if ($i) { $i } else { T "brak" "none" }), $w)
        }
    }
    Write-Host (T "Gotowe." "Done.") -ForegroundColor Green
} catch { Write-Host "$(T "[BŁĄD]" "[ERROR]") $($_.Exception.Message)" -ForegroundColor Red; exit 1 }

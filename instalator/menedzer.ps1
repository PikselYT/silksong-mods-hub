# Silnik instalatora modów: czyta katalog, sprawdza wydania, instaluje, aktualizuje i usuwa mody.
# Okno (okno.ps1) woła te same funkcje. Bez okna:
#   menedzer.ps1 -Lista | -Zainstaluj id,id | -Usun id  [-GameDir "D:\Gry\..."]
param(
    [string]$GameDir = "",
    [string]$Zainstaluj = "", [string]$Usun = "", [switch]$Lista,
    [string]$Katalog = "",   # katalog z dysku zamiast ze strony (testy)
    [string]$Paczki = "",    # wydania z folderu na dysku zamiast z GitHuba (testy)
    [switch]$TylkoFunkcje
)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
$NoPause = $true
$Here = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $Here "wspolne.ps1")
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$Agent = @{ "User-Agent" = "silksong-mody" }
$KatalogAdres = "https://pikselyt.github.io/silksong-mody/mody.json"

# Zastępuje wersję z wspolne.ps1: błąd ma wrócić do okna, a nie zamknąć program.
function Fail([string]$msg) { throw $msg }

# Tekst moda z katalogu w wybranym języku. Bez tłumaczenia zostaje polski.
function Get-Text($m, [string]$pole) { if (-not $Polski -and $m.en -and $m.en.$pole) { $m.en.$pole } else { $m.$pole } }
# Mody dla graczy innego języka (np. spolszczenie w angielskim oknie) idą na koniec listy.
function Get-Mods { $moj = if ($Polski) { "pl" } else { "en" }; @($Mod.mody | Where-Object { -not $_.jezyk -or $_.jezyk -eq $moj }) + @($Mod.mody | Where-Object { $_.jezyk -and $_.jezyk -ne $moj }) }

# Nazwy z katalogu trafiają do ścieżek i adresów, więc przechodzą tylko w znanej postaci.
function Assert-Catalog($k) {
    if ($k.wersja -ne 1) { throw (T "Katalog modów jest nowszy niż ten instalator. Pobierz nowy instalator ze strony." "The mod list is newer than this installer. Download the new installer from the website.") }
    foreach ($m in $k.mody) {
        if ($m.id -notmatch '^[a-z0-9_.-]+$' -or $m.folder -notmatch '^[A-Za-z0-9_-]+$' -or $m.repo -notmatch '^PikselYT/[A-Za-z0-9_.-]+$') { throw (T "Katalog modów ma błędny wpis: $($m.nazwa)" "The mod list has an invalid entry: $($m.nazwa)") }
    }
    return $k
}

function Get-Catalog {
    $local = if ($Katalog) { $Katalog } else { Join-Path $Here "mody.json" }
    $bundled = Assert-Catalog ([IO.File]::ReadAllText($local, [Text.Encoding]::UTF8) | ConvertFrom-Json)
    if ($Katalog) { return $bundled }
    try {
        $web = New-Object Net.WebClient
        $web.Encoding = [Text.Encoding]::UTF8
        $web.Headers.Add("User-Agent", "silksong-mody")
        $online = $web.DownloadString($KatalogAdres) | ConvertFrom-Json
    } catch { return $bundled }   # strona nie odpowiada: wystarczy lista dołączona do instalatora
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

# Zwraca najnowsze wydanie albo $null, gdy mod nie ma jeszcze publicznego wydania.
function Get-Release($m) {
    $pattern = '^' + [regex]::Escape($m.folder) + '-(\d+(\.\d+)+)-sam-plugin\.zip$'
    if ($Paczki) {
        $dir = Join-Path $Paczki $m.folder
        if (-not (Test-Path -LiteralPath $dir)) { return $null }
        $assets = @(Get-ChildItem -LiteralPath $dir -File | ForEach-Object { [pscustomobject]@{ name = $_.Name; browser_download_url = $_.FullName } })
    } else {
        try { $assets = @((Invoke-RestMethod -Uri "https://api.github.com/repos/$($m.repo)/releases/latest" -UseBasicParsing -Headers $Agent -TimeoutSec 20).assets) }
        catch {
            if ($_.Exception.Response -and [int]$_.Exception.Response.StatusCode -eq 404) { return $null }
            throw (T "Nie udało się połączyć z GitHubem. Sprawdź internet i spróbuj później. ($($_.Exception.Message))" "Could not connect to GitHub. Check your internet connection and try later. ($($_.Exception.Message))")
        }
    }
    $zip = $assets | Where-Object { $_.name -match $pattern } | Sort-Object { [version]([regex]::Match($_.name, $pattern).Groups[1].Value) } | Select-Object -Last 1
    $sums = $assets | Where-Object { $_.name -eq "SHA256SUMS.txt" } | Select-Object -First 1
    if (-not $zip -or -not $sums) { return $null }
    return [pscustomobject]@{ Wersja = [version]([regex]::Match($zip.name, $pattern).Groups[1].Value); Zip = $zip; Sumy = $sums }
}

function Get-Asset($asset, [string]$dir) {
    $to = Join-Path $dir $asset.name
    if ($Paczki) { Copy-Item -LiteralPath $asset.browser_download_url $to }
    else { Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $to -UseBasicParsing -Headers $Agent }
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
    $work = Join-Path ([IO.Path]::GetTempPath()) ("silksong-mody-" + [Guid]::NewGuid().ToString("N"))
    try {
        $ready = @(foreach ($m in $mods) {
            & $say "$(T "Pobieram" "Downloading"): $(Get-Text $m nazwa)"
            $r = Get-Release $m
            if (-not $r) { throw (T "Mod '$($m.nazwa)' nie ma jeszcze publicznego wydania." "'$(Get-Text $m nazwa)' has no public release yet.") }
            $dir = Join-Path $work $m.folder
            New-Item -ItemType Directory -Force $dir | Out-Null
            $zip = Get-Asset $r.Zip $dir
            $line = [IO.File]::ReadAllLines((Get-Asset $r.Sumy $dir)) | Where-Object { $_.EndsWith("*$($r.Zip.name)") } | Select-Object -First 1
            $expected = if ($line) { ($line -split '\s+')[0].ToLower() }
            if (-not $expected -or (Get-Sha256 $zip) -ne $expected) { throw (T "Suma kontrolna moda '$($m.nazwa)' się nie zgadza. Nic nie zostało zmienione, spróbuj ponownie." "The checksum of '$(Get-Text $m nazwa)' does not match. Nothing was changed, try again.") }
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
            foreach ($p in (Join-Path $plugins $m.folder), (Join-Path $bep "config\$($m.id).cfg")) { if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force } }
        }
        $menuCfg = Join-Path $bep "config\$($Mod.menu.id).cfg"
        $menu = (Test-Path -LiteralPath $plugins) -and (Get-ChildItem -LiteralPath $plugins -Recurse -Filter "PikselytMenu.dll" | Select-Object -First 1)
        if (-not $menu -and (Test-Path -LiteralPath $menuCfg)) { Remove-Item -LiteralPath $menuCfg -Force }
        $other = (Test-Path -LiteralPath $plugins) -and (Get-ChildItem -LiteralPath $plugins -Force | Select-Object -First 1)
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
            Write-Host ((T "{0} | w grze: {1} | wydanie: {2}" "{0} | installed: {1} | release: {2}") -f (Get-Text $m nazwa), $(if ($i) { $i } else { T "brak" "none" }), $(if ($r) { $r.Wersja } else { T "brak" "none" }))
        }
    }
    Write-Host (T "Gotowe." "Done.") -ForegroundColor Green
} catch { Write-Host "$(T "[BŁĄD]" "[ERROR]") $($_.Exception.Message)" -ForegroundColor Red; exit 1 }

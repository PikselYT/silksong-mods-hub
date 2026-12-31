# Premiera modów: kolejność kroków

Kroki oznaczone **[ZGODA]** wychodzą na zewnątrz albo trudno je cofnąć. Robi je właściciel albo ktoś po jego wyraźnej zgodzie na ten konkretny krok. Reszta to sprawdzanie na własnym komputerze.

Polecenia są dla PowerShella, uruchamiane w folderze, w którym leżą obok siebie wszystkie repo (`silksong-mods-hub`, `silksong-stats`, `silksong-qol`, `silksong-boss-rematch`, `silksong-po-polsku`). Całość najlepiej zrobić za jednym razem, bo strony linkują do siebie nawzajem.

| Kolejność | Repo | Gałąź do wydania | Stan dziś |
|---|---|---|---|
| 1 | silksong-stats | `strona` | prywatne na GitHubie |
| 2 | silksong-qol | `publiczna` | prywatne na GitHubie, z nową historią (31.12.2026) |
| 3 | silksong-boss-rematch | `wybor-po-awatarach` | prywatne na GitHubie, bez wydania |
| 4 | silksong-mods-hub | `premiera` | prywatne na GitHubie |
| 5 | silksong-po-polsku | `strona-2.2` | publiczne, na żywo 2.1.4 |

Dlaczego tak: instalator pobiera mody z ich wydań, więc wydania muszą istnieć przed nim. Strona spolszczenia już ma ruch i linkuje do wszystkich pozostałych, więc zmienia się na końcu.

Repo z kroków 2, 3 i 4 już istnieją jako prywatne, więc pomiń tam `New-CzystaKopia` i `gh repo create`, a nowsze zmiany wypchnij: `git -C <repo> push origin <gałąź>:main`. W `silksong-qol` wypychaj tylko gałąź `publiczna`; starsze gałęzie mają w historii ścieżkę z komputera.

## 0. Przygotowanie

Konto i funkcje używane niżej. Wklej w całości do jednego okna PowerShella i nie zamykaj go do końca.

```powershell
gh auth switch --user PikselYT
gh api user --jq .login        # ma być PikselYT
$konto = "PikselYT"
$nazwisko = Read-Host "Nazwisko, którego szukać w historii"

# Autorzy, prywatne słowa i adresy e-mail w całej historii, także w usuniętych plikach. Dobry wynik: tylko PikselYT i nic więcej.
function Test-Historia([string]$repo) {
    "== $repo, autorzy:"; git -C $repo log --all --format="%an <%ae> / %cn <%ce>" | Sort-Object -Unique
    "== opisy commitów:"; git -C $repo log --all --format="%h %B" | Select-String "$nazwisko|Users[\\/]+$env:USERNAME|@(gmail|outlook|hotmail|o2|wp)\."
    "== treść plików:"; git -C $repo log --all --text --oneline --name-only "-G($nazwisko|Users.{1,2}$env:USERNAME|@(gmail|outlook|hotmail|o2|wp)\.)" --regexp-ignore-case
    "== zbudowane pliki:"; git -C $repo log --all --format= --name-only | Sort-Object -Unique | Where-Object { $_ -match "\.(pyc|dll|exe|pdb|zip)$" }
}

# Kopia repo z jednym commitem bez rodzica. Lokalne repo zostaje bez zmian. Zwraca folder kopii.
function New-CzystaKopia([string]$repo, [string]$galaz, [string]$opis) {
    $kopia = Join-Path $env:TEMP "$repo-czyste"
    if (Test-Path $kopia) { throw "Folder $kopia już istnieje. Obejrzyj go i usuń." }
    git clone -q --no-local --single-branch --no-tags --branch $galaz $repo $kopia
    git -C $kopia config user.name (git -C $repo config user.name)
    git -C $kopia config user.email (git -C $repo config user.email)
    git -C $kopia checkout -q --orphan czysta
    git -C $kopia commit -q -m $opis
    git -C $kopia remote remove origin
    git -C $kopia branch -q -D $galaz
    git -C $kopia branch -M main
    git -C $kopia reflog expire --expire=now --all
    git -C $kopia gc -q --prune=now
    return $kopia
}

# Wgrywa folder strona\ na gałąź gh-pages i włącza Pages. Istniejącej gałęzi dokłada commit, więc można go cofnąć.
function Publish-Strona([string]$repo) {
    $adres = "https://github.com/$konto/$repo.git"
    $kopia = Join-Path $env:TEMP "$repo-pages"
    if (Test-Path $kopia) { throw "Folder $kopia już istnieje. Obejrzyj go i usuń." }
    if (git ls-remote --heads $adres gh-pages) { git clone -q --single-branch --branch gh-pages $adres $kopia; git -C $kopia rm -q -r . }
    else { git init -q -b gh-pages $kopia; git -C $kopia remote add origin $adres }
    New-Item -ItemType Directory -Force $kopia | Out-Null
    Copy-Item "$repo\strona\*" $kopia -Recurse
    New-Item -ItemType File -Force "$kopia\.nojekyll" | Out-Null
    git -C $kopia config user.name (git -C $repo config user.name)
    git -C $kopia config user.email (git -C $repo config user.email)
    git -C $kopia add -A
    git -C $kopia commit -q -m "Strona moda"
    git -C $kopia push origin gh-pages
    gh api "repos/$konto/$repo/pages" --silent 2>$null
    if ($LASTEXITCODE) { gh api -X POST "repos/$konto/$repo/pages" -f "source[branch]=gh-pages" -f "source[path]=/" --silent }
}

# Wydanie moda: cztery pliki z release\. Bierze wersję z mod.json albo podaną.
function Publish-Wydanie([string]$repo, [string]$folder, [string]$wersja, [string]$tytul, [string]$opis) {
    $r = "$repo\release"
    $pliki = "$r\$folder-setup-$wersja.exe", "$r\$folder-$wersja.zip", "$r\$folder-$wersja-sam-plugin.zip", "$r\SHA256SUMS.txt"
    foreach ($p in $pliki) { if (-not (Test-Path $p)) { throw "Brakuje $p" } }
    foreach ($l in Get-Content "$r\SHA256SUMS.txt") {
        $suma, $nazwa = $l -split " \*", 2
        if ((Get-FileHash "$r\$nazwa").Hash -ne $suma) { throw "Zła suma: $nazwa" }
    }
    gh release create "v$wersja" $pliki --repo "$konto/$repo" --target main --title $tytul --notes $opis --latest
}
```

Kontrola przed pierwszym wypchnięciem:

- [ ] `Test-Historia` dla każdego z pięciu repo. Autorem wszędzie ma być PikselYT z adresem `noreply`. Oczekiwany wyjątek: `silksong-qol` ma w historii usunięty plik `.pyc` ze ścieżką z komputera, dlatego idzie z nową historią (krok 2).
- [ ] W każdym repo `git status` jest czysty, a gałąź z tabeli zawiera wszystko, co ma wyjść.
- [ ] `release\` każdego moda jest zbudowany po ostatniej zmianie w `src`, `menu` i `installer`. Jeśli nie: `build.ps1` w tym repo i jego testy z README.
- [ ] `silksong-mods-hub`: `build.ps1`, potem `testy\menedzer.ps1`. Ma się skończyć napisem „Wszystko działa”.
- [ ] Lista kontrolna wydania (skill `mody-do-gier`) dla spolszczenia, Statystyk i Wygody odhaczona.
- [ ] Zrzuty Walk z bossami na stronach pokazują obecny wygląd moda.
- [ ] Strony obejrzane lokalnie, po angielsku i po polsku, na szerokim ekranie i na telefonie.

## 1. Statystyki

Repo już jest na GitHubie, prywatne, a historia przechodzi kontrolę.

- [ ] **[ZGODA]** Wypchnięcie gałęzi z wydaniem jako `main`:
  ```powershell
  git -C silksong-stats push origin strona:main
  ```
- [ ] **[ZGODA]** Upublicznienie:
  ```powershell
  gh repo edit "$konto/silksong-stats" --visibility public --accept-visibility-change-consequences --homepage "https://pikselyt.github.io/silksong-stats/" --description "Enemy and boss health, weapon and skill damage. A mod for Hollow Knight: Silksong"
  ```
- [ ] **[ZGODA]** Wydanie i strona:
  ```powershell
  Publish-Wydanie silksong-stats SilksongStats 0.3.0 "Stats 0.3.0" "Zmiany / changes: CHANGELOG.md"
  Publish-Strona silksong-stats
  ```

## 2. Wygoda

- [ ] Nowa historia i jej kontrola. Druga komenda ma pokazać jeden commit i żadnych trafień:
  ```powershell
  $qol = New-CzystaKopia silksong-qol strona "Wygoda 0.2.0"
  Test-Historia $qol; git -C $qol log --oneline --all; git -C $qol status --short
  ```
- [ ] **[ZGODA]** Nowe repo, najpierw prywatne:
  ```powershell
  gh repo create "$konto/silksong-qol" --private --source $qol --push --description "Return to Bench, tool loadouts, fast dialogue and map marks. A mod for Hollow Knight: Silksong" --homepage "https://pikselyt.github.io/silksong-qol/"
  ```
- [ ] Przejrzyj repo na stronie GitHuba.
- [ ] **[ZGODA]** Upublicznienie, wydanie, strona:
  ```powershell
  gh repo edit "$konto/silksong-qol" --visibility public --accept-visibility-change-consequences
  Publish-Wydanie silksong-qol SilksongQol 0.2.0 "Quality of Life 0.2.0" "Zmiany / changes: CHANGELOG.md"
  Publish-Strona silksong-qol
  ```
- [ ] **[ZGODA]** Dalsza praca ma iść z czystej kopii. Stare repo przenieś do archiwum, a na jego miejsce daj kopię z `$qol` (razem z folderami `release` i `build`, których git nie pilnuje). Starych gałęzi nigdy nie wypychaj.

## 3. Walki z bossami, tylko zapowiedź

Strony pozostałych modów linkują do strony tego moda, więc strona musi powstać, choć wydania nie ma. Pages na darmowym koncie działa tylko z publicznego repo.

- [ ] Potwierdź gałąź i sprawdź stronę w `strona\`. Link do `releases/latest` tego moda nie ma jeszcze dokąd prowadzić, więc usuń go albo zamień na „w przygotowaniu”.
- [ ] **[ZGODA]** Repo, upublicznienie i strona, bez wydania:
  ```powershell
  $boss = New-CzystaKopia silksong-boss-rematch wybor-po-awatarach "Walki z bossami, prototyp"
  Test-Historia $boss
  gh repo create "$konto/silksong-boss-rematch" --private --source $boss --push --description "Fight beaten bosses again. A mod for Hollow Knight: Silksong, in the making" --homepage "https://pikselyt.github.io/silksong-boss-rematch/"
  gh repo edit "$konto/silksong-boss-rematch" --visibility public --accept-visibility-change-consequences
  Publish-Strona silksong-boss-rematch
  ```

Jeśli właściciel nie chce jeszcze pokazywać tego repo: pomiń krok, usuń linki do `silksong-boss-rematch` ze stron pozostałych modów, a w `docs/mody.json` wyczyść przy tym modzie pole `strona` (także w `en`) i uruchom `build.ps1`.

## 4. Strona zbiorcza

- [ ] **[ZGODA]** Repo i Pages. Tu strona leży w folderze `docs`, więc bez gałęzi `gh-pages`:
  ```powershell
  gh repo create "$konto/silksong-mods-hub" --private --description "Silksong mods and one installer for all of them" --homepage "https://pikselyt.github.io/silksong-mods-hub/"
  git -C silksong-mods-hub remote add origin "https://github.com/$konto/silksong-mods-hub.git"
  git -C silksong-mods-hub push origin premiera:main
  gh repo edit "$konto/silksong-mods-hub" --visibility public --accept-visibility-change-consequences
  gh api -X POST "repos/$konto/silksong-mods-hub/pages" -f "source[branch]=main" -f "source[path]=/docs" --silent
  ```
- [ ] Po kilku minutach katalog odpowiada:
  ```powershell
  (Invoke-RestMethod "https://pikselyt.github.io/silksong-mods-hub/mody.json").mody.folder
  ```

## 5. Spolszczenie 2.2.0, na razie bez strony

- [ ] W `CHANGELOG.md` zamień „2.2.0 (w przygotowaniu)” na wersję z datą.
- [ ] **[ZGODA]** Kod i wydanie. Od tej chwili `Aktualizuj.bat` u obecnych graczy pobiera nowe teksty:
  ```powershell
  git -C silksong-po-polsku push origin strona-2.2:main
  Publish-Wydanie silksong-po-polsku SilksongPL 2.2.0 "Spolszczenie 2.2.0" "Zmiany: CHANGELOG.md"
  ```

## 6. Wspólny instalator

- [ ] Instalator widzi prawdziwe wydania. Lista ma pokazać wersje przy trzech modach i „w przygotowaniu” przy walkach:
  ```powershell
  powershell -ExecutionPolicy Bypass -File silksong-mods-hub\instalator\menedzer.ps1 -Lista -Katalog silksong-mods-hub\docs\mody.json
  ```
- [ ] **[ZGODA]** Wydanie:
  ```powershell
  gh release create v1.0.0 silksong-mods-hub\release\SilksongModsHub.exe silksong-mods-hub\release\SHA256SUMS.txt --repo "$konto/silksong-mods-hub" --target main --title "Silksong Mods 1.0.0" --notes "One installer for all mods. / Jeden instalator do wszystkich modów." --latest
  ```

## 7. Strona spolszczenia

- [ ] **[ZGODA]** `Publish-Strona silksong-po-polsku`

## 8. Sprawdzenie po publikacji

Pages potrzebuje kilku minut, a przeglądarka pamięta stary plik do 10 minut.

- [ ] Wszystkie adresy odpowiadają kodem 200:
  ```powershell
  $adresy = foreach ($r in "silksong-mods-hub", "silksong-stats", "silksong-qol", "silksong-boss-rematch") { "https://pikselyt.github.io/$r/"; "https://pikselyt.github.io/$r/pl/" }
  $adresy += "https://pikselyt.github.io/silksong-po-polsku/", "https://pikselyt.github.io/silksong-mods-hub/mody.json", "https://pikselyt.github.io/silksong-mods-hub/img/og-en.jpg", "https://github.com/$konto/silksong-mods-hub/releases/latest/download/SilksongModsHub.exe"
  $adresy += foreach ($r in "silksong-stats", "silksong-qol", "silksong-po-polsku") { "https://github.com/$konto/$r/releases/latest/download/SHA256SUMS.txt" }
  foreach ($a in $adresy) { $kod = try { (Invoke-WebRequest $a -Method Head -UseBasicParsing).StatusCode } catch { $_.Exception.Message }; "$kod  $a" }
  ```
- [ ] Pobierz instalator przeglądarką ze strony, tak jak gracz. Windows ma pokazać niebieskie okno, a droga „Więcej informacji”, „Uruchom mimo to” ma działać.
- [ ] Przy zamkniętej grze zainstaluj wszystkie trzy mody, uruchom grę, sprawdź zakładkę Mody, zamknij grę, odznacz jeden mod i sprawdź, że zniknął tylko on.
- [ ] To samo na innym komputerze, najlepiej z grą ze Steama. Do premiery sprawdzano tylko wersję GOG.
- [ ] Kliknij wszystkie linki na stronie zbiorczej, po angielsku, po polsku i na telefonie.
- [ ] Wklej adres strony w prywatnej rozmowie na X albo Discordzie i zobacz, czy podgląd ma obrazek.
- [ ] Dopiero teraz **[ZGODA]** ogłoszenie.

## Gdy coś pójdzie nie tak

Zacznij od najmniejszego kroku. Wszystkie wymagają zgody, bo widzą je gracze.

| Kłopot | Co zrobić |
|---|---|
| Jeden mod psuje grę | W `docs/mody.json` dopisz przy nim `"zapowiedz": true`, uruchom `build.ps1`, wypchnij. Instalator czyta tę listę ze strony, więc po kilku minutach przestaje go proponować, bez nowej wersji programu. Kto ma mod, może go w instalatorze odznaczyć. |
| Zła nowa wersja, poprzednia była dobra | `gh release edit v<poprzednia> --repo "$konto/<repo>" --latest`. Nowi gracze dostaną starszą wersję. Kto ma już nowszą, zostaje przy niej, więc wydaj też poprawkę z wyższym numerem. |
| Wydanie ma złe pliki | Usuń je i zrób jeszcze raz: `gh release delete v<wersja> --repo "$konto/<repo>" --cleanup-tag`. Nie podmieniaj plików pod tym samym numerem, jeśli ktoś mógł je pobrać. |
| Błąd w instalatorze | `gh release delete v1.0.0 --repo "$konto/silksong-mods-hub" --cleanup-tag`. Przycisk na stronie przestaje działać, ale każdy mod nadal ma własny instalator na swojej stronie. |
| Zła strona moda | W folderze `%TEMP%\<repo>-pages`: `git revert --no-edit HEAD`, potem `git push origin gh-pages`. Dla spolszczenia wraca tak strona sprzed premiery. |
| Zła strona zbiorcza | `git revert` na `main` w `silksong-mods-hub` i wypchnięcie. Wyłączenie całkiem: `gh api -X DELETE "repos/$konto/silksong-mods-hub/pages"`. Instalator użyje wtedy listy dołączonej do pliku. |
| W repo widać coś prywatnego | `gh repo edit "$konto/<repo>" --visibility private --accept-visibility-change-consequences` i dopiero potem naprawianie historii. Uznaj, że ktoś mógł to już skopiować. |

## Gdy Walki z bossami będą gotowe

1. Wydanie w `silksong-boss-rematch`: `Publish-Wydanie silksong-boss-rematch SilksongBosses <wersja> ...`.
2. W `docs/mody.json` usuń przy nim `zapowiedz` i popraw opis oraz zrzuty, w obu README usuń dopisek.
3. `build.ps1`, `testy\menedzer.ps1`, wypchnięcie. Nowego wydania instalatora nie trzeba.

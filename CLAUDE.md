# silksong-mods-hub

Katalog, strona i wspólny instalator modów do Silksonga. Kodu modów tu nie ma: każdy ma własne repo i wydania.

## Zasady
- Repo dotyczy jednej gry. Mody do innej gry dostają własne repo zbiorcze.
- Lista modów jest tylko w `docs/mody.json`. `docs/index.html` (EN) i `docs/pl/index.html` (PL) są generowane, zmieniaj `strona/szablon.html` i uruchom `build.ps1`.
- Instalator nie zawiera modów, pobiera zaznaczone z najnowszych wydań na GitHubie. Ma zostać poniżej 1 MB.
- Najpierw pobranie i sprawdzenie sum wszystkich modów, dopiero potem zmiana w folderze gry.
- Cudzych modów i cudzego BepInEx nie ruszać.
- W repo nie ma plików gry ani jej kodu.
- Publikacja (push, wydanie, Pages) tylko za wyraźną zgodą właściciela.

## Dodanie moda
1. Wydanie moda musi mieć `<folder>-<wersja>-sam-plugin.zip` i `SHA256SUMS.txt`, a repo musi być publiczne.
2. Dopisz mod do `docs/mody.json`, zrzuty do `docs/img/`, opis po polsku i w `en`, wiersz do tabeli w obu README.
3. Uruchom `build.ps1` i `testy/menedzer.ps1`. Nowe wydanie instalatora nie jest potrzebne, bo czyta katalog ze strony.

Mod bez wydania dostaje `"zapowiedz": true`: strona i okno pokazują go na końcu jako „w przygotowaniu”, a zaznaczyć się go nie da. Przy wydaniu usuń to pole.

Zrzuty: strona angielska pokazuje grę po angielsku (`plikEn`), polska po polsku. Pole `strona` to adres polski, `en.strona` angielski.

Kolejność publikacji i wycofywanie: `docs-wewnetrzne/premiera.md`.

## Pułapki
- Pliki `.ps1`: UTF-8 z BOM i CRLF, bez polskich cudzysłowów, bo PowerShell traktuje je jak `"`.
- Instalator nie pyta `api.github.com` (limit 60 zapytań na godzinę z jednego adresu). Wersję i sumę bierze z `SHA256SUMS.txt` z najnowszego wydania.
- Test używa atrapy o innej nazwie `.exe`, więc działa też przy uruchomionej grze.
- `H` to alias `Get-History`, nie nazywaj tak funkcji.

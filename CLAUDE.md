# silksong-mody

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

## Pułapki
- Pliki `.ps1`: UTF-8 z BOM i CRLF, bez polskich cudzysłowów, bo PowerShell traktuje je jak `"`.
- `H` to alias `Get-History`, nie nazywaj tak funkcji.

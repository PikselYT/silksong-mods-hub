# Mody do Silksonga

[English](README.md) | [Strona](https://pikselyt.github.io/silksong-mods-hub/pl/)

Jeden instalator do modów PikselYT do Hollow Knight: Silksong. [Pobierz go](https://github.com/PikselYT/silksong-mods-hub/releases/latest/download/SilksongModsHub.exe), zaznacz, co chcesz mieć w grze, i kliknij jeden przycisk.

![Okno instalatora](docs/img/okno-pl.png)

- **Instalacja:** zaznacz mody. Instalator sam znajdzie grę i pobierze tylko to, co wybierzesz.
- **Aktualizacja:** otwórz ten sam plik jeszcze raz. Pokaże, które mody mają nowszą wersję. Ustawienia zostają.
- **Usuwanie:** odznacz mod. Znika razem ze swoimi ustawieniami. Po ostatnim znika też BepInEx, jeśli wgrał go ten instalator i nie korzystają z niego inne mody.

Działa na Windowsie. Mody nie podmieniają plików gry, a ich opcje są w grze w zakładce „Mody”. Instalator jest po polsku i po angielsku.

## Mody

| Mod | Co robi | Repo |
|---|---|---|
| [Spolszczenie](https://pikselyt.github.io/silksong-po-polsku/) | cała gra i dodatek Sea of Sorrow po polsku | [silksong-po-polsku](https://github.com/PikselYT/silksong-po-polsku) |
| [Statystyki](https://pikselyt.github.io/silksong-stats/pl/) | zdrowie przeciwników i bossów, obrażenia broni i umiejętności | [silksong-stats](https://github.com/PikselYT/silksong-stats) |
| [Wygoda](https://pikselyt.github.io/silksong-qol/pl/) | powrót do ławki, zestawy narzędzi, szybkie dialogi, szybszy początek, znaki na mapie | [silksong-qol](https://github.com/PikselYT/silksong-qol) |
| [Walki z bossami](https://pikselyt.github.io/silksong-boss-rematch/pl/) (w przygotowaniu) | powtórka walki z pokonanym bossem: czas, walka bez trafienia, zdrowie i obrażenia bossa do wyboru | [silksong-boss-rematch](https://github.com/PikselYT/silksong-boss-rematch) |

Mody są sprawdzane na wersji GOG 1.1.33502. Instalator szuka też gry ze Steama, ale tego jeszcze nie sprawdzono.

## Dla programistów

- `docs/mody.json`: katalog modów, jedyne źródło listy dla strony i instalatora.
- `instalator/`: `menedzer.ps1` pobiera, sprawdza sumy SHA-256, instaluje i usuwa; `okno.ps1` to okno; `Instalator.cs` pakuje całość w `.exe`.
- `strona/szablon.html`: wzór strony z tekstami `[[polski||angielski]]`. Przy budowaniu powstają z niego `docs/index.html` (po angielsku) i `docs/pl/index.html` (po polsku).
- `build.ps1`: buduje stronę i `release/SilksongModsHub.exe`.
- `testy/menedzer.ps1`: instalacja, aktualizacja, usuwanie i awarie (brak internetu, uszkodzone pobieranie, uruchomiona gra, brak gry) na atrapie gry.

## Autorzy

* **PikselYT:** pomysł, decyzje o wyglądzie i działaniu, sprawdzanie w grze.
* **Claude (AI firmy Anthropic):** instalator, strona i testy automatyczne oraz kod modów.

Projekt fanowski, niezwiązany z Team Cherry.

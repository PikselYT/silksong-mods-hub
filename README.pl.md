# Mody do Silksonga

[English](README.md)

Jeden instalator do modów PikselYT do Hollow Knight: Silksong. Zaznaczasz, co chcesz mieć w grze, i klikasz jeden przycisk.

![Okno instalatora](docs/img/okno-pl.png)

- **Instalacja:** zaznacz mody. Instalator sam znajdzie grę i pobierze tylko to, co wybierzesz.
- **Aktualizacja:** otwórz ten sam plik jeszcze raz. Pokaże, które mody mają nowszą wersję. Ustawienia zostają.
- **Usuwanie:** odznacz mod. Znika razem ze swoimi ustawieniami. Po ostatnim znika też BepInEx, jeśli wgrał go ten instalator i nie korzystają z niego inne mody.

Działa na Windowsie. Mody nie podmieniają plików gry, a ich opcje są w grze w zakładce „Mody”. Instalator jest po polsku i po angielsku.

## Mody

| Mod | Co robi | Repo |
|---|---|---|
| Spolszczenie | cała gra i dodatek Sea of Sorrow po polsku | [silksong-po-polsku](https://github.com/PikselYT/silksong-po-polsku) |
| Statystyki | zdrowie przeciwników i bossów, obrażenia broni i umiejętności | [silksong-statystyki](https://github.com/PikselYT/silksong-statystyki) |

## Dla programistów

- `docs/mody.json`: katalog modów, jedyne źródło listy dla strony i instalatora.
- `instalator/`: `menedzer.ps1` pobiera, sprawdza sumy SHA-256, instaluje i usuwa; `okno.ps1` to okno; `Instalator.cs` pakuje całość w `.exe`.
- `strona/szablon.html`: wzór strony z tekstami `[[polski||angielski]]`. Przy budowaniu powstają z niego `docs/index.html` (po angielsku) i `docs/pl/index.html` (po polsku).
- `build.ps1`: buduje stronę i `release/SilksongMody.exe`.
- `testy/menedzer.ps1`: instalacja, aktualizacja i usuwanie na atrapie gry.

Projekt fanowski, niezwiązany z Team Cherry.

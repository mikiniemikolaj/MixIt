<p align="center"><img src="MixIt/Assets.xcassets/AppIcon.appiconset/icon_256.png" width="128" alt="Logo MixIt"></p>

# MixIt

Mikser głośności w pasku menu macOS. Każdą uruchomioną aplikację ustawisz osobno: muzykę ciszej, rozmowę głośniej, resztę wyciszysz.

![Panel MixIt: z lewej lista aplikacji, z prawej otwarte karty auto-ściszania i wyłącznika czasowego](docs/panel.png)

*Na obrazku są przykładowe ustawienia.*

## Co potrafi

- **Głośność aplikacji:** osobny suwak dla każdej aplikacji. MixIt pamięta ustawienia po zamknięciu.
- **Wzmocnienie do 200%:** za cichą aplikację podgłośnisz powyżej 100%. Suwak zatrzymuje się najpierw na 100%, a ogranicznik pilnuje, żeby dźwięk nie trzeszczał.
- **Osobne wyjście:** kliknij nazwę aplikacji i wybierz, gdzie ma grać, na przykład muzyka na głośnikach, a rozmowa w słuchawkach. Gdy to urządzenie jest odłączone, aplikacja gra na zwykłym wyjściu.
- **Wyciszanie:** jednym kliknięciem wyciszysz aplikację albo zostawisz tylko jedną, a reszta ucichnie.
- **Wskaźnik dźwięku:** pasek grającej aplikacji rusza się razem z dźwiękiem.
- **Główna głośność i wyjście:** głośność całego Maca i wybór słuchawek lub głośników.
- **Profile:** zapisz obecne głośności i wyjścia pod własną nazwą i wracaj do nich jednym kliknięciem.
- **Auto-ściszanie:** wybierz aplikację, która je włącza (gdy używa mikrofonu albo gra dźwięk), oraz co ściszyć i do ilu procent.
- **Wyłącznik czasowy:** ucisza dźwięk po 15, 30, 45, 60, 90 lub 120 minutach. Ścisza stopniowo przez ostatnie 5 lub 15 minut albo przez cały czas, a na koniec zatrzymuje odtwarzanie i wycisza aplikacje, które grały.
- **Nowe wersje:** MixIt sam sprawdza, czy wyszła nowa wersja. Gdy wyjdzie, na ikonie w pasku menu pojawia się kropka, a w panelu przycisk **Pobierz**. Wyłączysz to w Ustawieniach MixIt.
- **Start razem z macOS:** włącza się przy pierwszym uruchomieniu z folderu Aplikacje. Wyłączysz go w Ustawieniach MixIt.

## Skróty

| Skrót | Co robi |
|---|---|
| <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>M</kbd> | otwiera MixIt |
| <kbd>⌃</kbd> <kbd>⌥</kbd> <kbd>1</kbd>–<kbd>9</kbd> | włącza profil o tym numerze |

Prawy przycisk myszy na profilu pozwala zapisać w nim obecne ustawienia, zmienić nazwę lub go usunąć.

## Instalacja

**[Pobierz MixIt.dmg](https://github.com/mikiniemikolaj/MixIt/releases/latest/download/MixIt.dmg)**, otwórz go i przeciągnij MixIt do folderu Aplikacje.

Aplikacja nie ma certyfikatu Apple, więc macOS zablokuje pierwsze uruchomienie. Wejdź w **Ustawienia systemowe → Prywatność i ochrona** i kliknij **Otwórz mimo to**.

Żeby zaktualizować MixIt, kliknij **Pobierz** w panelu, zakończ MixIt i przeciągnij nową wersję do folderu Aplikacje, zastępując starą.

## Instalacja ze źródeł

Potrzebujesz macOS 14.2 lub nowszego i Xcode 27. MixIt był sprawdzany tylko na macOS 27 i Macu z procesorem Apple.

1. Pobierz repozytorium i otwórz `MixIt.xcodeproj`.
2. Uruchom aplikację przez **Product → Run** (<kbd>⌘</kbd> <kbd>R</kbd>).
3. Żeby zainstalować ją na stałe, zbuduj wersję Release i przenieś `MixIt.app` do folderu Aplikacje:

```bash
xcodebuild -project MixIt.xcodeproj -scheme MixIt -configuration Release -derivedDataPath /tmp/mixit-build build
ditto /tmp/mixit-build/Build/Products/Release/MixIt.app /Applications/MixIt.app
```

## Zgoda na dostęp do dźwięku

Przy pierwszej zmianie głośności macOS zapyta o dostęp do dźwięku innych aplikacji. Bez tej zgody suwaki aplikacji nie działają. Zmienisz ją w **Ustawieniach systemowych → Prywatność i ochrona**.

MixIt niczego nie nagrywa i nie wysyła. Dźwięk jest przetwarzany na bieżąco i zostaje na Twoim Macu. Z internetem łączy się tylko po to, żeby sprawdzić na GitHubie numer najnowszej wersji.

## Jak to działa

MixIt nie instaluje sterownika audio. Korzysta z Core Audio process taps, czyli wbudowanej w macOS funkcji przechwytywania dźwięku wybranej aplikacji. Gdy zmienisz głośność lub wyjście aplikacji, MixIt wycisza jej oryginalny dźwięk i odtwarza go z nowymi ustawieniami. Tak samo działa ze wszystkimi grającymi aplikacjami, gdy włączony jest wyłącznik czasowy. Aplikacji ustawionej na 100% i zwykłe wyjście nie zmienia.

## Licencja

MixIt możesz za darmo pobierać i z niego korzystać, także po zbudowaniu ze źródeł na własny użytek. Bez zgody autora nie wolno go zmieniać, sprzedawać ani rozpowszechniać. Pełna treść jest w pliku [LICENSE](LICENSE).

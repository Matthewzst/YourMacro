# YourMacro

Kompletna aplikacja do śledzenia kalorii i makroskładników, zarządzania zawartością lodówki oraz dopasowywania przepisów kulinarnych (**Flutter** + **.NET 11 Minimal API** + **PostgreSQL 17** w **Dockerze**).

## Szybki start z Dockerem

1. Upewnij się, że **Docker Desktop** jest uruchomiony.
2. W katalogu głównym projektu uruchom bazę danych PostgreSQL oraz backend API:

```bash
docker compose up -d --build
```

Uruchomione serwisy:
- **PostgreSQL 17** (`yourmacro-db`): `localhost:5432` (automatycznie inicjalizowany schematem `db/init/01-schema.sql` oraz paczką startowych polskich produktów, jednostek miar, przepisów i kontem demo).
- **.NET 11 Web API** (`yourmacro-api`): `http://localhost:5000` (healthcheck: `http://localhost:5000/api/health`, OpenAPI: `http://localhost:5000/openapi/v1.json`).

### Opcjonalnie: uruchomienie także frontendu Flutter Web w Dockerze

Jeśli chcesz odpalić cały stos (PostgreSQL + API + Flutter Web na Nginx) wyłącznie w Dockerze:

```bash
docker compose --profile web up -d --build
```

Aplikacja webowa będzie dostępna pod adresem `http://localhost:8080`.

---

## Uruchomienie aplikacji Flutter lokalnie

Po uruchomieniu kontenerów (`docker compose up -d --build`):

```bash
flutter pub get
flutter run
```

Domyślny adres API dobiera się automatycznie:
- **Emulator Androida**: `http://10.0.2.2:5000`
- **Windows / Web (Chrome) / macOS / Linux**: `http://localhost:5000`
- **Fizyczny telefon w sieci Wi-Fi**: adres serwera można zmienić bezpośrednio w prawym górnym rogu ekranu logowania (np. `http://192.168.1.15:5000`) lub przekazać flagą `--dart-define=API_BASE_URL=http://...`.

### Konto demonstracyjne

Baza startuje z gotowym kontem demonstracyjnym (wypełnione cele makro, pomiary wagi, produkty w lodówce oraz przykładowe śniadanie):
- **E-mail**: `demo@yourmacro.pl`
- **Hasło**: `Demo123!`

---

## Główne moduły i architektura

- **`db/init/01-schema.sql`** — schemat PostgreSQL (`users`, `userGoals`, `weightLoss`, `foodItems`, `foodServingUnits`, `recipes`, `recipeIngredients`, `meals`, `mealItems`, `fridgeItems` + typy `ENUM`).
- **`api/`** — backend .NET 11 z autoryzacją **JWT Bearer**, hashowaniem haseł ASP.NET Identity, kalkulatorem **BMR/TDEE** (Mifflin-St Jeor) oraz endpointami:
  - `/api/auth` (`register`, `login`, `me`)
  - `/api/profile` (edycja danych sylwetki, cele makro `userGoals`, automatyczne wyliczanie zapotrzebowania, historia wagi `weightLoss`)
  - `/api/foods` (katalog zweryfikowanych oraz własnych produktów + jednostki miar `foodServingUnits`)
  - `/api/foods/openfoodfacts` (integracja z **Open Food Facts**: pełnotekstowe wyszukiwanie produktów, pobieranie wartości odżywczych po kodzie kreskowym EAN oraz automatyczny import do `foodItems` i `foodServingUnits` z deduplikacją po `barcode`)
  - `/api/fridge` (stan lodówki użytkownika z gramaturą i datami ważności)
  - `/api/recipes` (katalog i kreator przepisów z analizą dopasowania do zawartości lodówki oraz akcją *Ugotuj i odejmij składniki z lodówki*)
  - `/api/meals` (dzienny bilans kalorii i makroskładników z podziałem na `breakfast`, `lunch`, `dinner`, `snack`)
- **`lib/`** — aplikacja Flutter podzielona na warstwy `api/`, `config/`, `models/`, `screens/`, `state/`, `storage/`, `theme/`, `widgets/`.

# Migracja do Astro 7 (adapter 14) Implementation Plan

## Overview

Podnosimy Astro z 6.4.8 do 7.5.3, adapter `@astrojs/cloudflare` z 13.7.0 do 14.4.11 i `@astrojs/react` z 5.0.7 do 7.1.11. Zamyka to wszystkie 8 otwartych alertów Dependabota dla `astro` (w tym krytyczny) i 3 dla `sharp`. Sposób wdrażania się nie zmienia. Adapter 15 to osobna zmiana, po `S-25`.

## Current State Analysis

- `package.json` wymusza `vite` ^7.3.2 przez `overrides`, a Astro 7 potrzebuje Vite 8. Wpis pochodzi ze startera, nie z decyzji projektu.
- `astro.config.mjs` nie ustawia `compressHTML`, więc po migracji zadziałałaby nowa wartość domyślna `"jsx"`, która skleja tekst na 7 stronach publicznych.
- `npm run dev:e2e` uruchomione przez agenta AI przechodzi pod Astro 7 w tło i Playwright kończy się błędem. W CI problemu nie ma.
- Merge do `master` od razu wdraża na `https://temio.pl`.

Research sprawdził całość w kopii repo: build, lint, testy jednostkowe, testy tras z bazą i e2e przeszły bez zmian w `src/`. Przy planowaniu (2026-12-23) powtórzono w świeżej kopii lint, build, 919 testów jednostkowych, tabelę `checkOrigin`, ochronę tras i `wrangler deploy --dry-run`, tym razem z `compressHTML: true`. Wyniki są zgodne z researchem.

## Desired End State

Produkcja działa na Astro 7.5.x z adapterem 14.4.x. Nauczycielka nie widzi żadnej różnicy: te same teksty, te same ekrany, działa generowanie, logowanie i formularz kontaktowy. Dependabot nie ma otwartych alertów dla `astro` ani `sharp`. Test e2e pada, gdy ktoś usunie `compressHTML: true`.

### Key Discoveries:

- Asercje na sklejony tekst rozróżniają oba stany także pod `astro dev`, czyli tam, gdzie działa Playwright. Przy `"jsx"`: „Cena założycielska119 zł”, „0 złna zawsze”, „2026Wersja: 1.0”. Przy `true` tekst jest poprawny.
- Po usunięciu `overrides.vite` w drzewie jest jedna wersja Vite, 8.4.5.
- `@latest` i `npx @astrojs/upgrade` wybierają adapter 15, więc wersję 14 trzeba podać jawnie. `^14.4.11` sam nie przeskoczy na 15.
- 14.4.11 wyszło dzień przed 15.0.0 i od tego czasu nie było wydania w linii 14.
- Wiązania Workera są takie same jak dziś: `SESSION`, `EMAIL`, `IMAGES`, `ASSETS`, `LEGACY_HOST`, `CANONICAL_ORIGIN`.

## What We're NOT Doing

- Adapter 15, `cf`, `cloudflare.config.ts` i zmiany w panelu Workers Builds. Osobna zmiana po `S-25`.
- Wyłączanie sesji Astro (`session: false`), KV `SESSION` i bloku `previews`.
- Przechodzenie na `compressHTML: "jsx"` i dopisywanie `{" "}` w komponentach.
- Własna kontrola CSRF w middleware. Nowe zachowanie `checkOrigin` jest przyjęte świadomie.
- Alerty `css-what`, `domutils` i `esbuild`. Dwa pierwsze ciągnie `svgo`, zależność Astro.
- `npm audit fix --force`, który cofnąłby Astro do wersji 5.
- Sprzątanie `prebundledDeps` i dwóch błędów `astro check` w `fair-use.test.ts`, które są też na Astro 6.

## Implementation Approach

Trzy fazy, z których każda może zatrzymać następną: zmiana kodu z testem regresji, dowody na buildzie produkcyjnym, wydanie. Logiki aplikacji nie ruszamy. Cofnięcie to `npx wrangler rollback` albo revert PR-a; bazy zmiana nie dotyka.

## Critical Implementation Details

- **Node:** domyślna powłoka na tym komputerze ma 22.14.0, a Astro 7 wymaga co najmniej 22.23.4. Każdą sesję zaczyna `nvm use` (`.nvmrc` = 22.24.0).
- **Kolejność:** najpierw usunąć `overrides.vite`, potem instalować pakiety. Odwrotnie npm zostawi Vite 7 albo zgłosi konflikt.
- **Co równolegle, a co po kolei:** po `npx astro sync` lint, `npm test` i build można uruchomić jednocześnie (w próbie 28 s, tyle co sam lint). `test:db`, `test:db:api` i `test:e2e` dzielą jedną lokalną bazę, więc idą po kolei. `astro check` i `astro preview` w tym samym katalogu blokują sobie stan `.wrangler` i nie mogą działać razem.
- **Serwery uruchamiane przez agenta:** `astro dev` i `astro preview` przechodzą w tło. Z `--ignore-lock` zostają na pierwszym planie.

## Phase 1: Podbicie i testy regresji

### Overview

Gałąź, nowe wersje, dwie zmiany konfiguracji i testy, które łapią sklejony tekst.

### Changes Required:

#### 1. Gałąź

**Intent**: Zgodnie z regułą z `CLAUDE.md` pierwszy commit nie może trafić na `master`.

**Contract**: gałąź `chore/astro-7` z aktualnego `master`. Folder `context/changes/astro-7-migration/` wchodzi do niej razem ze zmianą.

#### 2. Zależności

**File**: `package.json`, `package-lock.json`

**Intent**: Podnieść trzy pakiety, usunąć wymuszone Vite 7 i sprawić, żeby e2e działało także w sesji agenta.

**Contract**: `astro` ^7.5.3, `@astrojs/cloudflare` ^14.4.11, `@astrojs/react` ^7.1.11. Cały klucz `overrides` znika, bo ma tylko `vite`. Skrypt `dev:e2e` to `astro dev --ignore-lock --config astro.config.e2e.mjs`. Skrypt `dev` zostaje bez zmian. Lockfile powstaje przez `npm install`, nie przez usunięcie i wygenerowanie od nowa, żeby nie podbić przy okazji innych pakietów.

#### 3. Konfiguracja Astro

**File**: `astro.config.mjs`

**Intent**: Zachować dotychczasowe spacje w HTML i opisać, jak dziś działa `checkOrigin`.

**Contract**: `compressHTML: true` na najwyższym poziomie, z komentarzem, że domyślne `"jsx"` skleja tekst między elementami, więc każdy nowy komponent mógłby po cichu zgubić spację. `security: { checkOrigin: true }` zostaje. Komentarz „On by default in Astro 6” traci numer wersji i zyskuje informację, że od Astro 7.3.6 najpierw decyduje `Sec-Fetch-Site`, a żądanie bez `Origin` i bez `Sec-Fetch-Site` przechodzi, co jest świadomą decyzją. `astro.config.e2e.mjs` i `astro.config.test.mjs` dziedziczą te ustawienia i nie wymagają zmian.

#### 4. Testy na sklejony tekst

**File**: `tests/e2e/founder-price.spec.ts`, `tests/e2e/legal-pages.spec.ts`

**Intent**: Złapać powrót sklejonego tekstu na stronie z cenami i w dokumencie prawnym. Globalne ustawienie jest jedno, więc dwie strony wystarczą.

**Contract**: na `/cennik`, bez logowania, karta „Basic” zawiera „Cena założycielska 119 zł”, a karta „Darmowy” zawiera „0 zł na zawsze”. Na `/regulamin` treść `main` pasuje do `/\d{4}\s+Wersja:/`: wzorzec zamiast pełnej daty, żeby nowa wersja regulaminu nie psuła testu, i `\s+`, bo Playwright nie normalizuje białych znaków przy wyrażeniach regularnych. Lokatory po roli, nazwy testów i komentarze według `tests/e2e/E2E-RULES.md`.

#### 5. Komentarze z numerem wersji

**File**: `src/env.d.ts`, `vitest.config.ts`

**Intent**: Komentarze nie powinny wskazywać wersji, której już nie używamy.

**Contract**: w `src/env.d.ts` „v13” zamienione na „od v13” w obu miejscach. W `vitest.config.ts` „Astro 6 dropped…” zamienione na „Since Astro 6…”. Same komentarze.

### Success Criteria:

#### Automated Verification:

- Gałąź to `chore/astro-7`: `git branch --show-current`
- `npm ls astro @astrojs/cloudflare @astrojs/react vite` pokazuje 7.5.x, 14.4.x, 7.1.x i wyłącznie Vite 8, bez błędów
- Lint, testy jednostkowe i build przechodzą (po `npx astro sync`, równolegle): `npm run lint`, `npm test`, `npm run build`
- Nowe asercje są czerwone po tymczasowym usunięciu `compressHTML: true` i zielone po jego przywróceniu: `npx playwright test founder-price legal-pages`

#### Manual Verification:

- Brak. Przegląd wzrokowy jest w fazie 2, na buildzie produkcyjnym.

**Implementation Note**: Po zielonych kryteriach automatycznych można od razu przejść do fazy 2.

---

## Phase 2: Sprawdzenie buildu produkcyjnego

### Overview

Dowody, że build produkcyjny zachowuje się jak dziś tam, gdzie zwykłe testy nie sięgają: CSRF, ochrona tras, wiązania, wygląd. Kod zmienia się tylko wtedy, gdy coś tu wyjdzie.

### Changes Required:

#### 1. `checkOrigin` i ochrona tras

**Intent**: Potwierdzić na buildzie z tej gałęzi tabelę z researchu (§4 i §5).

**Contract**: `npm run build`, potem `npx astro preview --ignore-lock --port 4398`. `POST /api/auth/signout` z `Content-Type: application/x-www-form-urlencoded`:

| Nagłówki | Oczekiwany status |
| --- | --- |
| obcy `Origin` | 403 |
| własny `Origin` | 302 |
| własny `Origin` + `Sec-Fetch-Site: cross-site` | 403 |
| brak obu | 302 (przyjęte świadomie) |
| tylko `Sec-Fetch-Site: same-origin` | 302 |

`GET` bez sesji na `/plan/month`, `/%70lan/month`, `/%2570lan/month`, `/plan%252Fmonth` i `//plan/month` daje 302 na `/auth/signin`. `curl` potrzebuje `--path-as-is`.

#### 2. Wiązania Workera

**Intent**: Upewnić się, że wdrożenie dostanie ten sam zestaw zasobów.

**Contract**: `npx wrangler deploy --dry-run` wypisuje `SESSION` (z tym samym id co w `wrangler.jsonc`), `EMAIL`, `IMAGES`, `ASSETS`, `LEGACY_HOST` i `CANONICAL_ORIGIN`. Uwaga: bez flagi `--dry-run` to samo polecenie wdraża na produkcję.

#### 3. Testy na lokalnej bazie

**Intent**: Pełny zestaw przed PR-em, w tym e2e na pustej pamięci Vite, bo tam wracał błąd F9.

**Contract**: wymaga `npx supabase start`. Przed e2e usunąć wygenerowany katalog `node_modules/.vite-e2e`, a port 4321 musi być wolny.

### Success Criteria:

#### Automated Verification:

- Tabela `checkOrigin` zgadza się w pięciu wierszach na `astro preview`
- Pięć wariantów adresu `/plan/month` bez sesji przekierowuje na logowanie
- `npx wrangler deploy --dry-run` pokazuje te same sześć wiązań
- Testy bazy przechodzą: `npm run test:db`, potem `npm run test:db:api`
- Pełny zestaw e2e przechodzi na pustej pamięci Vite, bez ponowień: `npm run test:e2e`

#### Manual Verification:

- `/`, `/cennik` (także odsyłacze w tabeli porównania) i `/regulamin` wyglądają jak na produkcji
- Ekrany po zalogowaniu wyglądają jak dziś: miesiąc, tydzień, dzień, ustawienia. Research porównał tekst tylko na stronach publicznych

**Implementation Note**: Po automatycznych kryteriach zatrzymaj się i poczekaj na potwierdzenie przeglądu wzrokowego.

---

## Phase 3: Dokumenty, wydanie i kontrola produkcji

### Overview

Aktualizacja dokumentów, PR, merge wykonany przez Janusza i sprawdzenie produkcji.

### Changes Required:

#### 1. Dokumenty

**File**: `CLAUDE.md`, `README.md`

**Intent**: Podać właściwą wersję i opisać zachowanie serwera dev u agenta.

**Contract**: `CLAUDE.md`: „Astro 7 SSR app”; przy `npm run dev` informacja, że uruchomione przez agenta przechodzi w tło, a zatrzymuje je `npx astro dev stop`; przy konwencjach zdanie, że `compressHTML: true` jest celowe. `README.md`: Astro v7. Przed commitem sprawdzić, że w `CLAUDE.md` nie ma bloku `BEGIN @przeprogramowani/10x-cli`, bo repo jest publiczne.

#### 2. Kolejność prac

**File**: `context/foundation/next-actions.md`

**Intent**: Zamknąć punkt 2 i zapisać adapter 15 z terminem.

**Contract**: punkt 2 odhaczony dopiero po kontroli produkcji, z numerem PR-a i listą alertów, które zostały. Nowy punkt 3: adapter 15 (`cf`, `cloudflare.config.ts`, polecenia w panelu Workers Builds) po `S-25`, wcześniej tylko wtedy, gdy poprawka bezpieczeństwa wyjdzie wyłącznie dla 15. Odsyłacz do §1 researchu.

#### 3. Wydanie

**Intent**: Wydać wtedy, gdy ktoś może od razu sprawdzić produkcję.

**Contract**: PR `chore/astro-7` → `master`. Merge robi Janusz, gdy wszystkie checki są zielone, podgląd gałęzi działa i ma około 15 minut na kontrolę. Gdy coś nie działa: `npx wrangler rollback`, a potem revert PR-a, bo samo cofnięcie wdrożenia znika przy następnym merge'u.

### Success Criteria:

#### Automated Verification:

- Cztery wymagane checki (`ci`, `db`, `e2e`, `content-safety-gate`) i `Workers Builds: 10x-preschool` są zielone na PR-ze: `gh pr checks`
- Po wdrożeniu `https://temio.pl/cennik` zawiera „Cena założycielska 119 zł” ze spacją (po usunięciu znaczników i złączeniu białych znaków)
- Po wdrożeniu nie ma otwartych alertów Dependabota dla `astro` ani `sharp`: `gh api 'repos/arantasar/temio/dependabot/alerts?state=open&per_page=100'`

#### Manual Verification:

- Podgląd gałęzi otwiera `/`, `/cennik` i stronę logowania
- Na `https://temio.pl` działa logowanie, wygenerowanie planu dnia prawdziwym modelem i wylogowanie
- Wiadomość z formularza `/kontakt` na produkcji dociera na skrzynkę właściciela

---

## Testing Strategy

### Unit Tests:

- Bez nowych testów. Istniejące przechodzą bez zmian.

### Integration Tests:

- Nowe asercje w dwóch istniejących specs e2e, pokazane na czerwono przed uznaniem za gotowe.
- Specs odwiedzające zmienione strony to `founder-price`, `legal-pages`, `help-and-contact` i `landing-topic-carry`. Wszystkie są w pełnym przebiegu z fazy 2.

### Manual Testing Steps:

1. Porównaj `/`, `/cennik` i `/regulamin` z lokalnego podglądu z `https://temio.pl`.
2. Przejdź miesiąc, tydzień, dzień i ustawienia po zalogowaniu.
3. Po wdrożeniu: zaloguj się, wygeneruj plan dnia, wyloguj się i wyślij wiadomość z `/kontakt`.

## Performance Considerations

Worker po kompresji rośnie z 1189 do około 1320 KiB. Nie wymaga to działania, chyba że wdrożenie zgłosi limit rozmiaru.

## Migration Notes

Brak migracji bazy i zmian w sekretach. Po pobraniu zmiany każdy lokalny klon wymaga `nvm use` i `npm install`.

## References

- Research: `context/changes/astro-7-migration/research.md`
- [Upgrade to Astro v7](https://docs.astro.build/en/guides/upgrade-to/v7/)
- Konfiguracja: `astro.config.mjs`, wrapper e2e: `astro.config.e2e.mjs`
- Lekcja „Kryterium weryfikacji musi móc nie przejść”: `context/foundation/lessons.md`

## Progress

> Convention: `- [ ]` pending, `- [x]` done. Append ` — <commit sha>` when a step lands. Do not rename step titles. See `references/progress-format.md`.

### Phase 1: Podbicie i testy regresji

#### Automated

- [x] 1.1 Gałąź to `chore/astro-7` — f59ef8f
- [x] 1.2 `npm ls` pokazuje Astro 7.5.x, adapter 14.4.x, React 7.1.x i wyłącznie Vite 8 — f59ef8f
- [x] 1.3 Lint, testy jednostkowe i build przechodzą — f59ef8f
- [x] 1.4 Nowe asercje są czerwone bez `compressHTML: true` i zielone z nim — f59ef8f

### Phase 2: Sprawdzenie buildu produkcyjnego

#### Automated

- [x] 2.1 Tabela `checkOrigin` zgadza się w pięciu wierszach — 8c53f61
- [x] 2.2 Pięć wariantów adresu `/plan/month` bez sesji przekierowuje na logowanie — 8c53f61
- [x] 2.3 `wrangler deploy --dry-run` pokazuje te same sześć wiązań — 8c53f61
- [x] 2.4 `test:db` i `test:db:api` przechodzą — 8c53f61
- [x] 2.5 Pełny zestaw e2e przechodzi na pustej pamięci Vite, bez ponowień — 8c53f61

#### Manual

- [x] 2.6 `/`, `/cennik` i `/regulamin` wyglądają jak na produkcji — potwierdzone przez Janusza 2026-12-24
- [x] 2.7 Ekrany po zalogowaniu wyglądają jak dziś — potwierdzone przez Janusza 2026-12-24

### Phase 3: Dokumenty, wydanie i kontrola produkcji

#### Automated

- [x] 3.1 Cztery wymagane checki i `Workers Builds` są zielone na PR-ze — 7ecb67f
- [x] 3.2 Po wdrożeniu `/cennik` na `temio.pl` ma tekst ze spacją — 3483fe4
- [x] 3.3 Po wdrożeniu nie ma otwartych alertów dla `astro` ani `sharp` — 3483fe4

#### Manual

- [x] 3.4 Podgląd gałęzi otwiera `/`, `/cennik` i stronę logowania — potwierdzone przez Janusza 2026-12-24
- [x] 3.5 Na produkcji działa logowanie, generowanie planu dnia i wylogowanie — potwierdzone przez Janusza 2026-12-24
- [x] 3.6 Wiadomość z `/kontakt` dociera na skrzynkę właściciela — potwierdzone przez Janusza 2026-12-24

# Migracja do Astro 7 (adapter 14) — Plan Brief

> Full plan: `context/changes/astro-7-migration/plan.md`
> Research: `context/changes/astro-7-migration/research.md`

## What & Why

Podnosimy Astro z 6.4.8 do 7.5.3 wraz z adapterem Cloudflare 14.4.11 i integracją React 7.1.11. Powodem są alerty bezpieczeństwa: poprawki części z nich, w tym krytycznej, są tylko w Astro 7.

## Starting Point

Aplikacja działa na najnowszym Astro 6. `package.json` wymusza Vite 7, a Astro 7 potrzebuje Vite 8. Próba w kopii repo przeszła bez zmian w `src/`.

## Desired End State

Produkcja działa na Astro 7, a nauczycielka nie widzi różnicy. Nie ma otwartych alertów dla `astro` ani `sharp`. Test pilnuje, żeby teksty na stronach się nie sklejały.

## Key Decisions Made

| Decision | Choice | Why (1 sentence) | Source |
| --- | --- | --- | --- |
| Wersja adaptera | 14.4.11, a 15 osobno | Wersja 15 zmienia sposób wdrażania i ustawienia w panelu Cloudflare. | Research, potwierdzone w planie |
| Termin adaptera 15 | Po `S-25` | Wdrożenia nie zmieniają się tuż przed terminem płatności 2027-02-20. | Plan |
| Białe znaki w HTML | `compressHTML: true` na stałe | Nowa wartość domyślna skleja tekst, np. „Cena założycielska119 zł”. | Plan |
| Słabsza kontrola żądań bez nagłówków | Przyjęta i opisana | Współczesne przeglądarki wysyłają `Origin` albo `Sec-Fetch-Site`, a żądania `cross-site` są teraz odrzucane. | Plan |
| Test na sklejony tekst | `/cennik` i `/regulamin` | Jedno ustawienie steruje wszystkimi stronami, więc dwie wystarczą. | Plan |
| Moment merge'u | Gdy wszystko zielone i jest czas na kontrolę | Merge od razu wdraża na produkcję. | Plan |

## Scope

**In scope:**

- trzy pakiety, usunięcie `overrides.vite`, `--ignore-lock` w `dev:e2e`
- `compressHTML: true` i asercje w dwóch istniejących specs e2e
- komentarze, `CLAUDE.md`, `README.md`, `next-actions.md`

**Out of scope:**

- adapter 15 i `cf`
- wyłączenie sesji Astro i KV `SESSION`
- własna kontrola CSRF
- alerty `css-what`, `domutils`, `esbuild`

## Architecture / Approach

Zmieniają się zależności i konfiguracja, nie logika aplikacji. Najpierw kod z testem, potem dowody na buildzie produkcyjnym, na końcu wydanie. Bazy zmiana nie dotyka.

## Phases at a Glance

| Phase | What it delivers | Key risk |
| --- | --- | --- |
| 1. Podbicie i testy regresji | Astro 7 na gałęzi, test łapiący sklejony tekst | Zły Node w powłoce (22.14 zamiast 22.24) |
| 2. Sprawdzenie buildu produkcyjnego | Potwierdzone CSRF, ochrona tras, wiązania, baza i e2e | Różnice w wyglądzie, których testy nie widzą |
| 3. Dokumenty, wydanie, kontrola | Astro 7 na `temio.pl`, zamknięte alerty | Pierwsze prawdziwe wdrożenie i wywołanie modelu z Astro 7 |

**Prerequisites:** Node 22.24.0 (`nvm use`), Docker z lokalną Supabase, `.dev.vars` i `.env.e2e`.
**Estimated effort:** jedna sesja pracy agenta i około 15 minut Janusza po merge'u, plus przegląd wzrokowy przed nim.

## Open Risks & Assumptions

- Wdrożenia przez Workers Builds i prawdziwego wywołania modelu z Astro 7 nikt jeszcze nie sprawdził. Pierwsze pokaże PR, drugie dopiero produkcja.
- Nie wiadomo, jak długo linia 14 adaptera będzie dostawać poprawki. Jeśli poprawka bezpieczeństwa wyjdzie tylko dla 15, tamta zmiana wchodzi wcześniej.
- Cofnięcie: `npx wrangler rollback`, a potem revert PR-a.

## Success Criteria (Summary)

- Logowanie, generowanie planu, wylogowanie i formularz kontaktowy działają na `https://temio.pl`.
- Teksty na stronach są takie jak dziś, a test pada, gdy się skleją.
- Dependabot nie ma otwartych alertów dla `astro` ani `sharp`.

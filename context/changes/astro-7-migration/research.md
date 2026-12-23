---
date: 2026-12-23T14:31:06+01:00
researcher: Janusz Guzowski
git_commit: c6b549b6ace69975db277f3cfece23c8e7b1ef5b
branch: master
repository: temio (arantasar/temio, public)
topic: "Migracja z Astro 6 do Astro 7 z nowym adapterem @astrojs/cloudflare"
tags: [research, codebase, astro, cloudflare, vite, dependencies, csrf, e2e]
status: complete
last_updated: 2026-12-23
last_updated_by: Janusz Guzowski
---

# Research: Migracja do Astro 7

**Date**: 2026-12-23T14:31:06+01:00
**Researcher**: Janusz Guzowski
**Git Commit**: `c6b549b` (HEAD = `origin/master`)
**Branch**: `master` (change nie ma jeszcze gałęzi; trzeba ją założyć przed pierwszym commitem)
**Repository**: `arantasar/temio`, publiczne

## Research Question

Punkt 2 aktualizacji zależności z `context/foundation/next-actions.md`: Astro 7 z nowym adapterem `@astrojs/cloudflare`. Zacząć od przewodnika migracji, sprawdzić `vite` w `overrides`, `astro.config.e2e.mjs` i generowanie na produkcji po merge'u.

## Summary

**Migracja jest mała, jeśli wybierzemy adapter 14, a nie najnowszy 15.** Próba w kopii repo poza drzewem roboczym (Astro 7.5.3, adapter 14.4.11, `@astrojs/react` 7.1.11, Vite 8.4.5, Node 22.24.0) przeszła bez zmian w `src/`: build, lint, 919 testów jednostkowych, 12 testów tras z bazą i 50 e2e.

Zielone testy nie pokazują jednak trzech rzeczy, które plan musi rozstrzygnąć:

1. **Adapter 14 czy 15.** Adapter 15 (wydany 2026-12-11) porzuca `wrangler` i `wrangler.jsonc` na rzecz `cf` i `cloudflare.config.ts`. To osobna migracja wdrożeń. Rekomendacja: teraz 14.4.11, a 15 jako osobna zmiana.
2. **Znikające spacje.** Astro 7 domyślnie usuwa białe znaki jak JSX. Na 7 z 13 porównanych stron z treścią tekst się skleja, np. „Cena założycielska119 zł”, a żaden test tego nie łapie. `compressHTML: true` przywraca tekst.
3. **E2e uruchamiane przez agenta.** Astro 7 wykrywa agenta AI i przenosi `astro dev` w tło, więc Playwright kończy się błędem `Process from config.webServer exited early`. W warunkach CI problemu nie ma. `--ignore-lock` w `dev:e2e` go usuwa.

Po migracji powinno się zamknąć 11 z 21 otwartych alertów Dependabota, w tym wszystkie 8 dla `astro` (także krytyczny) i 3 dla `sharp`. Zostaną `css-what` i `domutils`, bo ciągnie je `svgo` 4.1.0, zależność samego Astro.

## Detailed Findings

### 1. Wersje i wybór adaptera

| Pakiet | Dziś | Cel | Uwagi |
| --- | --- | --- | --- |
| `astro` | 6.4.8 | 7.5.3 | wymaga Node ≥ 22.23.4; `.nvmrc` ma 22.24.0 |
| `@astrojs/cloudflare` | 13.7.0 | **14.4.11** | wymaga `wrangler` ^4.125.0; w repo jest 4.175.0 |
| `@astrojs/react` | 5.0.7 | 7.1.11 | dwa majory: Vite 8, potem Oxc zamiast Babela |
| `vite` | 7.3.8 | 8.4.5 | przez `astro` |
| `vitest`, `@tailwindcss/vite`, `@astrojs/sitemap`, `@astrojs/check` | — | bez zmian | działają z Vite 8 w obecnych wersjach |

`npx @astrojs/upgrade` i `@latest` wybierają adapter 15, więc wersję 14 trzeba podać jawnie. `^14.4.11` nie przeskoczy sam na 15.

**Czego wymaga adapter 15** (sprawdzone w osobnej kopii):

- Build z samym `wrangler.jsonc` kończy się błędem z odesłaniem do `cf migrate`.
- `npx cf migrate` tworzy `cloudflare.config.ts` z `throw` do ręcznego usunięcia, bo blok `previews` wymaga przeglądu. Zmienia też `package.json`, `tsconfig.json` i `.gitignore`. Po usunięciu `throw` build przechodzi.
- Changelog podaje flagę `--bundler vite`, ale `cf` 1.3.0 jej nie zna.
- Build trafia do `.cloudflare/output/v1/` zamiast `dist/`.
- W panelu Workers Builds trzeba w tym samym momencie zmienić polecenia wdrożenia: domyślne `npx wrangler deploy` i `npx wrangler preview` na `cf deploy` i `npx cf previews deploy`. Panel jest poza repo, a merge wdraża od razu.
- Do sprawdzenia zostają sekrety produkcyjne, wiązanie `EMAIL` i dokumentacja.

Adapter 14 zostawia to wszystko bez zmian. `wrangler deploy --dry-run` pokazał te same wiązania co dziś: `SESSION`, `EMAIL`, `IMAGES`, `ASSETS`, `LEGACY_HOST`, `CANONICAL_ORIGIN`.

### 2. `overrides.vite` trzeba usunąć

[`package.json:73-75`](https://github.com/arantasar/temio/blob/c6b549b6ace69975db277f3cfece23c8e7b1ef5b/package.json#L73-L75) wymusza `vite` ^7.3.2, a Astro 7 potrzebuje ^8.4.2. Wpis pochodzi ze startera (`4f377e5`), nie z decyzji projektu. Bez niego w drzewie jest jedna wersja Vite, 8.4.5.

### 3. Białe znaki w HTML (`compressHTML`)

Porównano HTML 14 adresów z produkcyjnego builda Astro 6 i 7 (`astro preview`). Statusy odpowiedzi i układ znaczników są takie same. Przy domyślnym `"jsx"` tekst różni się na `/`, `/cennik`, `/pomoc`, `/kontakt`, `/kontakt/wyslano`, `/regulamin`, `/polityka-prywatnosci`:

- „0 zł na zawsze” → „0 złna zawsze”
- „Cena założycielska 119 zł / rok” → „Cena założycielska119 zł / rok”
- „Obowiązuje od: 17 października 2026 Wersja: 1.0” → „…2026Wersja: 1.0”
- „Dinozaury 5–9 października” → „Dinozaury5–9 października”

Część tych miejsc leży w kontenerach flex i na ekranie może wyglądać tak samo, ale tekst dla czytnika ekranu, wyszukiwarki i kopiowania jest sklejony.

Z `compressHTML: true` tekst jest identyczny wszędzie poza `/cennik`. Tam spacje **przybywają**: „cały miesiąc 1” zamiast „cały miesiąc1” (odsyłacz w `<sup>`) i „— nie dotyczy”. Dotyczy to [`ComparisonCellView.astro:58`](https://github.com/arantasar/temio/blob/c6b549b6ace69975db277f3cfece23c8e7b1ef5b/src/components/billing/ComparisonCellView.astro#L58): Astro 6 gubiło spację, która jest w źródle. Efekt jest kosmetyczny, do obejrzenia na stronie.

Strony po zalogowaniu sprawdziły tylko e2e, bez porównania tekstu.

### 4. `checkOrigin` działa inaczej

Od tej kontroli zależą formularze bez tokenu CSRF: wylogowanie, zmiana hasła i usunięcie konta ([`astro.config.mjs:56-61`](https://github.com/arantasar/temio/blob/c6b549b6ace69975db277f3cfece23c8e7b1ef5b/astro.config.mjs#L56-L61)). Zmiana weszła w Astro 7.3.6 (PR #15595). Wyniki `POST /api/auth/signout` na buildach produkcyjnych:

| Żądanie (formularz) | Astro 6 | Astro 7 |
| --- | --- | --- |
| obcy `Origin` | 403 | 403 |
| własny `Origin` | 302 | 302 |
| `Sec-Fetch-Site: cross-site`, własny `Origin` | 302 | **403** |
| brak `Origin` i `Sec-Fetch-Site` | 403 | **302** |
| `Sec-Fetch-Site: same-origin`, brak `Origin` | 403 | **302** |

Dla współczesnych przeglądarek ochrona zostaje i jest nieco ostrzejsza, bo decyduje najpierw `Sec-Fetch-Site`. Żądanie bez obu nagłówków przechodzi: to klient spoza przeglądarki albo bardzo stara przeglądarka. Przy ataku CSRF z przeglądarki przynajmniej jeden z nich zwykle jest obecny. Jawne `security: { checkOrigin: true }` musi zostać.

Żądania `application/json` z obcym `Origin` ta kontrola przepuszcza w obu wersjach; przeglądarka blokuje je przez preflight CORS. Migracja tego nie zmienia.

### 5. Middleware i ochrona tras

`/plan/month`, `/%70lan/month`, `/%2570lan/month`, `/plan%252Fmonth`, `/plan/month/` i `//plan/month` bez sesji dają 302 na logowanie w obu wersjach. Niepoprawne kodowanie (`/%C0%AF`) daje 400 zamiast 404.

### 6. Serwer dev i e2e

- **Wrapper e2e działa.** `transform` z [`astro.config.e2e.mjs`](https://github.com/arantasar/temio/blob/c6b549b6ace69975db277f3cfece23c8e7b1ef5b/astro.config.e2e.mjs) kieruje wywołania na atrapę także pod Vite 8.
- **CI.** Przebieg z `CI=true`, bez zmiennych agenta, na pustej pamięci Vite i z niezmienionym `dev:e2e`: 50/50, bez ponowień, 21,8 s. Problem F9 nie wrócił. `prebundledDeps` zostawić; czy lista jest nadal potrzebna, nie sprawdzano.
- **Agent.** W sesji Claude Code `astro dev` i `astro preview` przechodzą w tło (`astro/dist/cli/agent.js`), a polecenie od razu się kończy. Z `astro dev --ignore-lock --config astro.config.e2e.mjs` pełny zestaw przeszedł 50/50 w takiej sesji.
- Zwykłe `npm run dev` uruchomione przez agenta zostaje w tle. Zatrzymuje je `npx astro dev stop`. Warto to dopisać do `CLAUDE.md`.
- `astro check` i podgląd w tym samym katalogu blokują sobie lokalny stan `.wrangler` (`SQLITE_BUSY`), a wszystkie strony dają 500. Zdarzyło się to na Astro 6 w tej próbie. Nie uruchamiać ich równolegle.

### 7. Pozostałe zmiany łamiące

| Zmiana | Wpływ |
| --- | --- |
| Kompilator w Rust, ostrzejszy dla HTML | Brak: 72 pliki `.astro` w repo, build i lint przechodzą, znaczniki bez zmian |
| Sätteri zamiast remark/rehype | Brak: dokumenty prawne mają ten sam tekst, `id` i linki |
| Lightning CSS, prefiksy | Żaden prefiks nie zniknął. `min-width` zapisane jako `width>=`, co wymaga Safari 16.4+, a tyle wymaga już Tailwind 4 |
| React: usunięta opcja `babel` | Brak: używamy `react()` bez opcji |
| Zarezerwowane `src/fetch.ts` | Brak: nie ma takiego pliku |
| `astro:transitions`, `@astrojs/db`, Container API, flagi `experimental` | Nieużywane |
| `astro:env`, `cloudflare:workers`, `locals.cfContext` | Bez zmian; formularz kontaktowy przechodzi w e2e |
| `astro check` | 2 błędy w `fair-use.test.ts:96`, takie same na Astro 6; nie jest w CI |

Worker po kompresji: 1189 → 1319 KiB. Build: 9,4 → 3,9 s (pojedyncze pomiary pod obciążeniem, orientacyjnie).

### 8. Alerty Dependabota

| Pakiet | Otwarte | Po migracji |
| --- | --- | --- |
| `astro` | 8 (1 krytyczny) | zamknięte: najwyższa wymagana wersja to 7.4.7 |
| `sharp` | 3 | zamknięte: 0.35.6 i 0.35.5 |
| `esbuild` | 1 (niski, tylko dev na Windows) | zostaje 0.27.7, dopóki nie zadziała `npm audit fix` |
| `css-what`, `domutils` | 9 | zostają: `svgo` 4.1.0 → `css-select` 6.0.0. Najnowsze `svgo` nadal ma te zakresy |

`npm audit` pokazuje po migracji 11 pozycji, tyle samo co przed nią, bo liczy pakiety zależne, a nie alerty. Nie nadaje się na kryterium sukcesu. `npm audit fix --force` cofnąłby Astro do 5.15.9, więc nie wolno go użyć.

Krytyczny alert `astro` naprawia już 7.2.8, a nie 7.4.7. Wersja 7.4.7 zamyka ostatni z ośmiu.

## Zakres zmian

1. `package.json` i lockfile: trzy pakiety, usunięte `overrides.vite`, `--ignore-lock` w `dev:e2e`.
2. `astro.config.mjs`: `compressHTML: true` z komentarzem dlaczego. Komentarz „On by default in Astro 6” do poprawienia.
3. Komentarze z numerem wersji: `src/env.d.ts:15,24` (adapter v13), `vitest.config.ts:12` (Astro 6).
4. `CLAUDE.md`: „Astro 6 SSR app”, `astro dev` w tle u agenta.
5. `next-actions.md`: odhaczenie i adapter 15 jako osobny punkt.

## Weryfikacja w planie

- Lint, `npm test`, build, `test:db:api` i e2e. `npm run test:db` (pgTAP) nie było uruchamiane w tej próbie: to sam SQL, CI i tak je sprawdzi.
- **Test na sklejony tekst**, który potrafi nie przejść: bez `compressHTML: true` ma być czerwony (lekcja „Kryterium weryfikacji musi móc nie przejść”). Np. asercja e2e na „Cena założycielska 119 zł”; najpierw sprawdzić, że Playwright odróżnia oba stany.
- Tabela `checkOrigin` z punktu 4 powtórzona na buildzie.
- Przegląd wzrokowy `/`, `/cennik` i ekranów planu.
- Zielony check `Workers Builds` i podgląd gałęzi przed merge'em.
- Po merge'u: generowanie na `https://temio.pl`, logowanie, wylogowanie, formularz kontaktowy.

Zmiana nie dotyka plików z filtra `content-safety-gate`, więc płatna bramka się nie uruchomi. Brak migracji bazy; cofnięcie to revert albo `wrangler rollback`.

## Historical Context

- PR #5 (`531be6f`): Astro 6.4.8 i Node 22.24.0. Te same próby middleware i `checkOrigin` posłużyły tu za wzór.
- `context/archive/2026-09-29-design-foundation/follow-ups/review-fixes.md` (F9): niestabilne e2e na zimnej pamięci Vite.
- `context/archive/2026-10-28-testing-ci-gates-e2e/research.md`: dlaczego atrapa LLM jest wrapperem konfiguracji.
- PR #2 / `6fe9655`: identyfikator KV w `previews`; ten blok wymaga ręcznej pracy przy adapterze 15.

## Źródła

- [Upgrade to Astro v7](https://docs.astro.build/en/guides/upgrade-to/v7/)
- [Adapter Cloudflare](https://docs.astro.build/en/guides/integrations-guide/cloudflare/) i changelogi `astro`, `@astrojs/cloudflare`, `@astrojs/react` z `withastro/astro`
- [Migrate a Wrangler project](https://developers.cloudflare.com/cf/wrangler/migrate/), [Workers Builds: configuration](https://developers.cloudflare.com/workers/ci-cd/builds/configuration/)

## Open Questions

1. **Adapter 14 teraz, 15 osobno?** Rekomendacja: tak. Kiedy robić 15, zwłaszcza względem `S-25` i terminu płatności 2027-02-20? Jak długo linia 14 będzie dostawać poprawki, nie ustalono.
2. **`compressHTML: true` na stałe czy przejście na `"jsx"`** z jawnymi `{" "}`? Rekomendacja: `true`, bo każdy nowy komponent mógłby inaczej po cichu zgubić spację.
3. **Czy wyłączyć sesje Astro (`session: false`)?** Aplikacja ich nie używa, więc odpadłyby KV `SESSION` i blok `previews`. To uprościłoby późniejszy adapter 15, ale nie należy do tej zmiany.
4. **Nieprzetestowane:** prawdziwe wdrożenie przez Workers Builds i wywołanie prawdziwego dostawcy LLM z Astro 7.

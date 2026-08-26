# Rules for AI

## Git

**Every product slice from S-03 (`week-generation`) onwards starts on a feature branch.** Before the *first* commit of a new change, run `git branch --show-current`; if it says `master`, branch first. This is not conditional on the size of the change.

F-01 and earlier work was committed straight to `master` by design. S-01 and S-02 were not — they landed on `master` against the convention and it went unnoticed until the S-02 implementation review, which is why the rule is written down here rather than left as a habit.

Exceptions: edits to `context/foundation/*`, and closing out a slice already in progress on `master`.

## Commands

- `npm run dev` — start dev server (Cloudflare workerd runtime)

- `npm run build` — production build (SSR via `@astrojs/cloudflare`)

- `npm run preview` — preview production build

- `npm run lint` — ESLint with type-checked rules

- `npm run lint:fix` — auto-fix lint issues

- `npm run format` — Prettier (includes prettier-plugin-astro + prettier-plugin-tailwindcss)

Pre-commit hooks: husky + lint-staged runs `eslint --fix` on `*.{ts,tsx,astro}` and `prettier --write` on `*.{json,css,md}`.

## Architecture

**Astro 6 SSR app** with React 19 islands, Tailwind 4, Supabase auth, and shadcn/ui components. Deployed to Cloudflare Workers.

### Rendering mode

Full server-side rendering `output: "server"` in astro.config.mjs). All pages are server-rendered by default. API routes must export `const prerender = false`.

### Auth flow

- `src/lib/supabase.ts` — creates a Supabase SSR client using `@supabase/ssr` with cookie-based sessions. Uses `astro:env/server` for `SUPABASE_URL` and `SUPABASE_KEY` (server-only secrets declared in astro.config.mjs `env.schema`).

- `src/middleware.ts` — runs on every request, resolves the current user, attaches to `context.locals.user`. Redirects unauthenticated users away from routes listed in `PROTECTED_ROUTES`.

- API endpoints: `src/pages/api/auth/{signin,signup,signout}.ts`

- Auth pages: `src/pages/auth/{signin,signup,confirm-email}.astro`

- Home screen of the signed-in app: `src/pages/plan/month.astro` (protected via the `/plan` prefix in `PROTECTED_ROUTES`; `/` redirects a signed-in user there)

### Key conventions

- **Path alias**: `@/*` maps to `./src/*` (tsconfig paths).

- **Astro components** for static content/layout; **React components** only for elements that need `useState`, `useReducer`, or direct DOM event handlers (click, input, submit). Use Astro for everything else, including components that only display data passed as props.

- **Tailwind class merging**: use the `cn()` helper from `@/lib/utils` (clsx + tailwind-merge) for conditional/merged class names. Do not concatenate class strings manually.

- **shadcn/ui**: components live in `src/components/ui/`, "new-york" style variant. Install new ones with `npx shadcn@latest add [name]`.

- **API routes**: use uppercase `GET`, `POST` exports; validate input with zod.

- **Supabase migrations**: `supabase/migrations/` using naming format `YYYYMMDDHHmmss_short_description.sql`. Always enable RLS on new tables with granular per-operation, per-role policies.

- **React**: no Next.js directives ("use client" etc.). Extract hooks to `src/components/hooks/`.

- **Services/helpers** go in `src/lib/`. Move to `src/lib/services/` when a function touches more than one Supabase table, or when the same logic is called from more than one API route.

- **Shared types** (entities, DTOs) go in `src/types.ts`.

### Environment

- Node.js version: see `@.nvmrc`

- Env var names: see `@.env.example`. Copy to `.env` for Node or `.dev.vars` for Cloudflare local dev. Cloudflare local dev: secrets go in `.dev.vars` (gitignored — this is easy to miss).

- Local Supabase: `npx supabase start` (requires Docker)

- Deploy: `npx wrangler deploy` (requires Cloudflare account + `wrangler` auth)

## CI

See `@.github/workflows/ci.yml`. Requires `SUPABASE_URL` and `SUPABASE_KEY` as repository secrets for the build step.

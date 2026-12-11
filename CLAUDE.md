# Miami Neon Run ("+1 Cop Every Second")

Fast incremental Roblox chase game: every second one more cop joins the pursuit. Escape through
Palm Shores, a fictional neon coastal city, grab cash, upgrade and unlock cars, rebirth and survive
longer.

## Read first

1. This file.
2. GDD (design source of truth, includes non-negotiable IP rules): `C:\Dev\Vault\Vault\Wiki\neon-heat-gdd.md`
3. Org code and product rules (they apply here): `C:\Users\tomyb\source\repos\Chupetoblox\CLAUDE.md`
4. `docs/DEVELOPMENT.md` (setup, architecture, testing).

Read-only Roblox reference: `C:\Users\tomyb\source\repos\Chupetoblox\_reference\adam-does-roblox-vault`
(read only the notes you need, TL;DR first, skip `vip-locked`; Creator Docs win on conflicts).
Vault writing rules: `C:\Dev\Vault\Vault\CLAUDE.md`.

## IP rules (never break these)

No "GTA", "Grand Theft Auto", "Vice City", "Leonida", "Rockstar", their characters, logos, fonts,
wanted stars, maps or landmarks. Anywhere: code, assets, page. The city is "Palm Shores".

## Stack

Luau `--!strict` · Rojo · Wally · StyLua · Selene · Lune (headless tests) · ProfileStore.
Tool versions are pinned with Rokit.

## Commands

| Task | Command |
|---|---|
| Install tools | `rokit install` |
| Install packages | `wally install`, then `rojo sourcemap default.project.json -o sourcemap.json` and `wally-package-types --sourcemap sourcemap.json ServerPackages/` |
| Live sync to Studio | `rojo serve` (then Connect in the Studio Rojo plugin) |
| Build place file | `rojo build default.project.json -o miami-neon-run.rbxl` |
| Format / check | `stylua src tests scripts` / `stylua --check src tests scripts` |
| Lint | `selene src tests scripts` |
| Type check | `lune run scripts/analyze` |
| Unit tests | `lune run tests/run` |

## Layout

```
src/server        entry point + services (authoritative game logic)
src/client        entry point + controllers (input, rendering, UI)
src/shared/config design data (cars, upgrades, zones, police, prices, missions)
src/shared/logic  pure logic, testable without Studio
src/shared/art    part builders used by both server (garage) and client (run)
tests             headless specs for the pure logic
docs              technical notes
```

## Conventions

- Identifiers in English: camelCase functions/variables, PascalCase modules and types. Comments in Spanish.
- One server entry point and one client entry point; two-phase boot (`init`, then `start`). No loose scripts.
- Server-authoritative: the client only requests and displays. Every remote is declared in
  `shared/net/Remotes`, typed, validated and rate limited.
- Balance lives in data modules under `src/shared/config`; logic never hardcodes tuning numbers.
- Pure logic uses relative string requires so Lune can run it.
- Short functions with one responsibility. No TODOs, placeholders or pseudocode.
- No paid random items, no fake timers, no deceptive pressure.

## Git flow

- Branch from `develop` (`feature/...`); never commit to `develop` or `main` directly.
- Small commits. Commit messages, PRs and issues in English.
- Never add co-author or AI attribution lines to commits or PR descriptions.
- Do not push or open a PR until the user has seen screenshots and approved.
- PRs target `develop`. After the PR, add one entry to `C:\Dev\Vault\Vault\Wiki\neon-heat-bitacora.md`.

## Studio testing

The `Roblox_Studio` MCP server is registered at user scope. Test every phase in Studio (play, read
Output, screenshots) before starting the next one.

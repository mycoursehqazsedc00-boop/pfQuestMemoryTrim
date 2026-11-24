# pfQuestMemoryTrim

Standalone companion addon for `pfQuest` and `pfQuest-turtle` that trims unused locale tables from `pfDB` on login without editing any upstream files.

## Client Mods / Dependencies
| Addon / Mod | Role | Required? |
|---|---|---|
| `pfQuest` / `pfQuest-turtle` | Target `pfDB` locale tables trimmed to save ~70–100 MB Lua memory | Optional (target) |
| `pfUI` | Registers a Thirdparty entry in pfUI Settings when enabled | Optional |

*(Pure Vanilla Lua 5.0 — works with or without any client DLL mods and has zero `OnUpdate` overhead.)*

## Features
- **Automatic Login Trim:** Removes unused `pfDB` locale tables (`deDE`, `esES`, `frFR`, `koKR`, `ptBR`, `ruRU`, `zhTW`, and `-turtle` variants) at `PLAYER_LOGIN` and runs a single `collectgarbage()`.
- **Keeps `enUS` + `zhCN` by Default:** Preserves `enUS`, the active `GetLocale()`, and `zhCN` (for Chinese item/quest lookups or `WoWTranslate`).
- **Interactive UI (`/pfqtrim` / `/pfqt`):** Check or uncheck any supported language (`enUS`, `zhCN`, `zhTW`, `deDE`, `esES`, `frFR`, `koKR`, `ptBR`, `ruRU`), view live `pfQuest` / `pfQuest-turtle` memory usage, trigger **Trim Now** or **enUS Only**, toggle auto-trim, or **Reload UI** when enabling a previously trimmed language. Auto-skins with `pfUI` when loaded.
- **Slash Commands:** Full CLI control for listing, adding, removing, and trimming languages.
- **Optional `pfUI` Integration:** Adds **Thirdparty → pfQuest Memory Trim** inside `pfUI` Settings (toggleable).

## Usage
- `/pfqtrim` or `/pfqt` — Open/close the UI menu.
- `/pfqtrim list` — List all 9 supported languages and whether each is loaded or trimmed.
- `/pfqtrim add <locale>` — Enable a language (e.g., `/pfqtrim add deDE`); `/reload` to load it if already trimmed.
- `/pfqtrim remove <locale>` — Disable and immediately trim a language from RAM.
- `/pfqtrim enonly` — Keep only `enUS` (+ active client locale) and trim all other languages immediately.
- `/pfqtrim trim` — Trim all disabled languages immediately.
- `/pfqtrim auto [on|off]` — Toggle auto-trim on login.
- `/pfqtrim pfui [on|off]` — Toggle `pfUI` Settings integration.
- `/pfqtrim status` — Show current Lua memory usage and trim stats.

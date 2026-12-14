# pfQuestMemoryTrim

Standalone companion addon for `pfQuest` and `pfQuest-turtle` that trims unused locale tables from `pfDB` on login without editing any upstream files.

## Client Mods / Dependencies
| Addon / Mod | Role | Required? |
|---|---|---|
| `ClassicAPI` (`v1.25.2+`) | `C_AddOns` (1-click Raid/Quest Mode addon toggling, `pfExtend` toggle, metadata), `GetAddOnMemoryUsage`, and `GetAddOnCPUUsage` (when `scriptProfile=1`) | Optional |
| `pfQuest` / `pfQuest-turtle` / `pfExtend` | Target `pfDB` locale tables trimmed to save ~40–100 MB Lua memory; full suite toggleable for raids | Optional (target) |
| `pfUI` | Auto-skins the `/pfqtrim` UI and registers **Thirdparty → pfQuest Memory Trim** in pfUI Settings | Optional |

*(Pure Vanilla Lua 5.0 — works with or without any client DLL mods and has zero `OnUpdate` overhead.)*

## Features
- **Automatic Login Trim:** Removes unused `pfDB` locale tables (`deDE`, `esES`, `frFR`, `koKR`, `ptBR`, `ruRU`, `zhTW`, and `-turtle` variants) at `PLAYER_LOGIN` and runs a single `collectgarbage()`.
- **Keeps `enUS` + `zhCN` by Default:** Preserves `enUS`, the active `GetLocale()`, and `zhCN` (for Chinese item/quest lookups or `WoWTranslate`).
- **Interactive UI (`/pfqtrim` / `/pfqt`):** Check or uncheck any supported language (`enUS`, `zhCN`, `zhTW`, `deDE`, `esES`, `frFR`, `koKR`, `ptBR`, `ruRU`), view live `pfQuest` / `pfQuest-turtle` / `pfExtend` memory usage, trigger **Trim Now** or **enUS Only**, toggle **Raid Mode** / **pfExtend** (with ClassicAPI), toggle auto-trim / silent login, or **Reload UI** when pending changes require a reload. Auto-skins with `pfUI` when loaded.
- **Slash Commands:** Full CLI control for listing, adding, removing, trimming languages, and switching Raid/Quest Mode.
- **Optional `pfUI` Integration:** Adds **Thirdparty → pfQuest Memory Trim** inside `pfUI` Settings (Open Menu, Trim Now, Raid Mode, Quest Mode).

## Usage
- `/pfqtrim` or `/pfqt` — Open/close the UI menu.
- `/pfqtrim list` — List all 9 supported languages and whether each is loaded or trimmed.
- `/pfqtrim add <locale>` — Enable a language (e.g., `/pfqtrim add deDE`); `/reload` to load it if already trimmed.
- `/pfqtrim remove <locale>` — Disable and immediately trim a language from RAM.
- `/pfqtrim enonly` — Keep only `enUS` (+ active client locale) and trim all other languages immediately.
- `/pfqtrim trim` — Trim all disabled languages immediately.
- `/pfqtrim raid` — Disable `pfQuest`, `pfQuest-turtle`, and `pfExtend` for this character and reload UI (requires ClassicAPI).
- `/pfqtrim quest` — Enable `pfQuest` and `pfQuest-turtle` for this character and reload UI (requires ClassicAPI).
- `/pfqtrim pfextend [on|off]` — Toggle `pfExtend` for this character (requires ClassicAPI).
- `/pfqtrim auto [on|off]` — Toggle auto-trim on login.
- `/pfqtrim silent [on|off]` — Toggle silent login (hide chat trim summary).
- `/pfqtrim pfui [on|off]` — Toggle `pfUI` Settings integration.
- `/pfqtrim status` — Show Lua memory, `pfQuest`/`pfQuest-turtle`/`pfExtend` memory, and CPU usage (when `scriptProfile` is `1`).

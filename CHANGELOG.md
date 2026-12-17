# Changelog

## Unreleased
- Export a board as a clean A4 PDF report (summary, then cards column by column with priority, due date, tags, agents and notes), from the Export menu or `export_board` with `format: pdf`
- Export the whole tab (main board and all its phases) in every format, or just the current phase: two dedicated submenus in the board menu, and "Exporter l'onglet" in a tab's context menu. JSON files keep the phases and re-import with them; CSV gets a Phase column, `export_board` a `with_phases` option
- Error messages say "Alvéa board" instead of "Kanban board"

## 1.0.0 — 2026-12-05
- Kanba is now Alvéa, a kanban for your AI agents: new honeycomb icon (in the menu bar too), honey theme, the name in the window, toolbar, welcome text, About and menus
- Renamed everywhere: bundle id `fr.williamperret.alvea`, data folder `~/Library/Application Support/Alvea` (the old Ruche or Kanban folder and all settings move over at first launch), `ALVEA_DATA` / `ALVEA_PORT` (`RUCHE_DATA` / `RUCHE_PORT` still work for now), MCP server `alvea` with its title, `Alvea.app`
- The MCP URL and port are unchanged; re-add the server under the name `alvea` (the quick setup does it for Claude Code)
- New fonts from the Ruche family: Ruche Sans for the interface, Ruche Display for big titles, Ruche Mono for code (they keep the Ruche name)
- Darker honey in light mode for readable contrast (WCAG AA)
- Toolbar grouped by role (view, board, create, search); board actions in one menu; destructive buttons red, the main action honey
- Link a board to a GitHub repo: the tab shows the repo's logo, a toolbar button opens it, issue numbers in notes link to GitHub, and get_boards filters by repo
- Checklists in cards: tick items in the side panel, progress shown on the card
- MCP: instructions sent on connect and an `orchestrate` prompt (a goal becomes cards assigned to agents, one sub-agent per card)
- An AI moving its own card or ticking its checklist applies at once, without review
- The app stays in the menu bar when its window is closed, so the MCP server keeps running; "Open at login"
- Undo (⌘Z) for every board change, drag animations, Return makes a new line in the notes
- About window with the version and this changelog
- Quick setup at first launch: connect Claude Code, open at login, data folder
- Review: notes shown as rendered Markdown (a readable one-line summary in the list)
- Tags and priorities no longer wrap in narrow columns

## 0.3.0 — 2026-11-28
- Phase reordering (app and MCP), due list, MCP fixes
- Monorepo: the macOS app moved to apps/macos, root justfile with per-platform modules
- MCP: add_cards and update_cards batch tools
- get_boards: card notes only when a board is asked for

## 0.2.0 — 2026-11-25
- MCP server built into the app (Streamable HTTP on localhost:47821), tools ported to Swift
- Review diff detail panel, choosable data folder with file watching
- Agent icon tooltip with name, model and effort
- MCP set_filter: an AI can set the app's priority, tag, agent or text filter

## 0.1.0 — 2026-11-22
First public release: a native macOS kanban that AI assistants drive through an MCP server while you approve every change.
- Boards as tabs, phases (sub-boards), templates, JSON import, CSV and Markdown export
- Cards with tags, priority, due date, drag to reorder, and a side panel with Markdown notes
- Agents on cards (an AI or yourself) with model and effort; official AI logos
- Review screen: AI proposals shown as a diff, accepted all at once or change by change

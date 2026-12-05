<p align="center"><img src="docs/icon.png" width="120" alt="Alvéa icon"></p>

<h1 align="center">Alvéa</h1>

<p align="center">The kanban for your AI agents: a fast, native macOS board they plan and work on, with you approving every change.</p>

[![M8ven Score](https://m8ven.ai/badge/mcp/perretwilliam-kanba-92amp2?v=365e7e4ac19c5e5cb10f35b453e92f66)](https://m8ven.ai/mcp/perretwilliam-kanba-92amp2?s=readme)

![Alvéa board](docs/board.png)

## Features

- **Native SwiftUI** app for macOS 26+: tabs, drag & drop, search, filters, tags, priorities and due dates, in a honey theme.
- **Quick setup** at first launch (and from the Alvéa menu): connect Claude Code in one click (or copy the command for other AIs), open at login, choose the data folder.
- **Lives in the menu bar**: close the window and Alvéa keeps running, so your AIs can still reach it. It idles at 0% CPU: no polling, only file and socket events.
- **Multiple boards** with custom columns and colors, plus ready-made **templates**. Delete them all and you get a welcome page.
- **Manual card order**: drag cards to rank them within a column (top = do first). AI clients read and set the order too (`position`, `reorder_cards`).
- **Phases**: split a board into sub-boards (e.g. the phases of a project), each with its own columns and cards; drag to reorder them.
- **GitHub repo**: link a board to its repo (tab's context menu). The tab shows the repo's logo, the toolbar's GitHub button opens it, `#123` in notes links to that issue or PR, and an AI working in the repo finds its board with `get_boards(repo: …)`.
- **Checklists**: `- [ ]` lines in a card's notes become checkboxes you tick in its panel; the card shows the progress (2/5). AIs write them as plain Markdown.
- **Due list**: the calendar button lists every unfinished dated card across open boards (late, today, next 7 days, later); click one to open it.
- **Import** a board from JSON; **export** it as JSON, CSV (opens in Excel) or Markdown.
- **Plain JSON storage** in a folder you choose (Projets menu → *Dossier des données…*; default `~/Library/Application Support/Alvea`). If the folder already holds a `boards.json`, it is loaded; otherwise your boards are copied there. The app watches the folder and the file, so manual edits, scripts, a synced or dropped-in `boards.json` are picked up live.
- **AI-ready via MCP**: Alvéa runs a local MCP server (nothing else to install), so Claude, Codex, Cursor, Gemini… can read your boards and propose changes. Assign cards to AIs (several allowed) with the model and effort level.
- **Orchestration**: `/mcp__alvea__orchestrate <goal>` in Claude Code turns a goal into cards, each assigned to an agent with its model and effort; you approve the plan in Alvéa, then one sub-agent per card runs it and keeps its card up to date (an AI moving or ticking a card assigned to it needs no approval; anything else does). Every MCP client also gets Alvéa's usage instructions on connect.
- **Review before apply**: AI edits are never written directly. They arrive as a git-diff-like proposal that you accept all at once or change by change; click a change to open its full before/after in a side panel, with notes rendered as Markdown.
- **About window** with the version and the [changelog](CHANGELOG.md).
- Toasts tell you what happened, with the logo of whoever did it (you or the AI).

![An AI proposal in review, with the detail of one change](docs/proposal.png)

> The app UI is currently in French.

## Install

Download the latest `Alvea-X.Y.Z.dmg` from [Releases](https://github.com/PerretWilliam/alvea/releases) and drag Alvéa to Applications, or build it yourself (macOS 26+, Xcode command line tools, Swift 6):

```bash
git clone https://github.com/PerretWilliam/alvea.git
cd ruche
just macos build
open Alvea.app
```

## Use it with an AI (MCP)

```bash
npx -y add-mcp http://localhost:47821/mcp -g
```

(or, for Claude Code only: `claude mcp add --scope user --transport http alvea http://localhost:47821/mcp`, which the quick setup runs for you). The server introduces itself as **Alvéa**, with its version and icon, to clients that show them. The server lives inside the app, on this machine only (`localhost`): Alvéa must be running, but its window need not be open: closed, it stays in the menu bar. Tick **Ouvrir à la connexion** in that menu and the server is always there.

Then ask your assistant things like *"add a high-priority card about the release to my board"*. The change appears in Alvéa as **N à valider**; open it, tick what you want, and apply.

> Coming from Ruche (or Kanba before it)? The first launch of Alvéa moves your data folder and settings over. The MCP URL and port are unchanged, but the server is now named `alvea`: re-add it under that name (`claude mcp remove ruche`, then the command above). `RUCHE_DATA` / `RUCHE_PORT` still work for this version; use `ALVEA_DATA` / `ALVEA_PORT`.

Available tools: `get_boards`, `add_card`, `add_cards`, `update_card`, `update_cards`, `reorder_cards`, `delete_card`, `clear_last_column`, `add_column`, `update_column`, `delete_column`, `add_board`, `update_board`, `select_board`, `set_filter`, `delete_board`, `export_board`, `import_board`.

How it works: tools build a proposal (the base state plus the proposed state) in memory. The app diffs the two by entity id, so edits you make in the meantime are preserved; click a change to see it in detail. Only `select_board` and `set_filter` (what is on screen) are applied immediately.

## Project layout

```
apps/macos/Sources/Alvea/   SwiftUI app (Model, Views, Components, Support)
apps/macos/tools/make-icon.py  regenerates Icon.icns and docs/icon.png
apps/macos/build.sh  builds Alvea.app (version = the root VERSION file)
CHANGELOG.md  release notes (shown in the app's About window)
```

See [CLAUDE.md](CLAUDE.md) for the data format.

## Contributing

Issues and pull requests are welcome — see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). Bundled fonts: Ruche Sans, Display and Mono (`apps/macos/Fonts`), under the SIL Open Font License (`OFL.txt`).

## Releases & tests

Releases are published automatically when the `VERSION` file changes on `main` (ad-hoc signed app: right-click → Open the first time). See [CONTRIBUTING.md](CONTRIBUTING.md) for `just macos test` / `just macos cover` (100% line coverage of the logic layer, MCP server included).

AI logos are from [Simple Icons](https://simpleicons.org) (CC0); the marks belong to their owners and only identify the AI assigned to a card.

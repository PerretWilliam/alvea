import Foundation

/// What the server tells clients beyond the tools: its instructions (sent on `initialize`, which clients add to the
/// model's context) and its prompts (slash commands in clients such as Claude Code: `/mcp__alvea__orchestrate`).
enum MCPGuide {
    static let instructions = """
    Alvéa is the user's kanban app. Plan and track work in it, not in plan files.
    - Find the board: in a git repo, get_boards(repo: <output of `git remote get-url origin`>); otherwise get_boards() lists the boards. Pass `board` when reading cards.
    - One card = one task: short title, details in `notes` (Markdown; a checklist is `- [ ] item` lines), column = progress (the last column = done), `agents` = who does it (name, model, effort; `me` = the user).
    - Writes are proposals the user approves in the app; the next tool result says how they answered. Exception: progress on a card assigned to you (moving it to another column, ticking its checklist) is applied at once. Batch with add_cards / update_cards, never one call per card.
    - Working on a card: move it to the in-progress column when you start, tick its checklist (`- [x]`) as items are done, move it to the last column when finished; write blockers in its notes.
    - Orchestrating sub-agents: put the plan on the board first (one card per sub-agent task, with its agent, model and effort), wait for the user's approval, then give each sub-agent its board and card id. The prompt `orchestrate` has the full method.
    """

    static let prompts: [[String: Any]] = [[
        "name": "orchestrate",
        "description": "Plan a goal on the Alvéa board as cards assigned to agents (model + effort), wait for the user's approval, then run one sub-agent per card.",
        "arguments": [["name": "goal", "description": "what to achieve", "required": true]],
    ]]

    /// prompts/get: the messages of a prompt; nil for an unknown prompt or a missing argument.
    static func prompt(_ name: String, _ args: [String: Any]) -> [[String: Any]]? {
        guard name == "orchestrate", let goal = args["goal"] as? String, !goal.isEmpty else { return nil }
        return [["role": "user", "content": ["type": "text", "text": orchestrate(goal)]]]
    }

    static func orchestrate(_ goal: String) -> String { """
    You are the orchestrator for this goal: \(goal)

    1. Find the board (see the alvea server's instructions) and read it with get_boards(board: …), so you do not duplicate existing cards.
    2. Split the goal into tasks that one sub-agent can each finish alone; tasks running at the same time must not touch the same files. Create one card per task in a single add_cards call: short title; notes with the context the sub-agent needs and a `- [ ]` checklist of done criteria; priority; agents = [{name, model, effort}] chosen with this grid (adapt it to the agents you can actually spawn):
       - mechanical change, rename, docs, simple tests: claude · haiku · low
       - ordinary feature or bug fix: claude · sonnet · medium
       - architecture, tricky debugging, security, cross-cutting refactor: claude · opus · high
       - independent review of a finished change: another vendor if you can run one (e.g. codex), else claude · opus · high
       - needs a human decision, an account or an access you lack: me
       Put the cards in the first column in execution order; write dependencies in the notes ("After: <card title>").
    3. Stop and tell the user the plan is waiting for their approval in Alvéa. Spawn nothing before they accept: the next tool result says how they answered. Then re-read the board: they may have changed agents, models or efforts; follow their version, and skip cards they refused.
    4. Spawn one sub-agent per approved card whose dependencies are done, with that card's model and effort, in parallel when independent. Cards assigned to `me` are for the user: do not do them. Give each sub-agent the board name, its card id and this rule: move the card to the in-progress column when you start, tick its checklist items with update_card as they are done, move it to the last column when finished, and write any blocker in its notes.
    5. As sub-agents finish, check their work, start the cards that are now unblocked and keep the board current. End with a short summary of what was done and what is left.
    """ }
}

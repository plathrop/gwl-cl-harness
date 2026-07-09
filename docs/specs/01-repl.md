# Spec: Issue #1 — Minimal REPL Shell

**Status:** Implemented (initial version)<br/>
**Scope:** Scaffolding-scale. Builds on Layer 0; conversation
threading is wired in (shared `*context*` list).<br/>

## 1. Goal

A minimal, interactive text REPL the user can drive from a running
Lisp image. The user types a message, hits Enter, the agent responds,
repeat. `/quit` exits. Started by calling `(repl)`.

Its real job is to **establish the renderer, the slash-command
dispatch, and the loop shape** so that conversation threading and tool
dispatch slot in without rewriting it.

## 2. Non-goals (explicit)

- **No line-editing library.** Plain `read-line`. Arrow keys /
  backspace / shift-enter are deferred per `docs/DESIGN.md` open
  questions. One line of input = one message; Enter sends.
- **No system prompt.** System-prompt management is Layer 3+.
- **No streaming.** Batch-only, per the settled decisions.
- **No interrupting a hanging HTTP request.** That's a real Layer 2
  feature.

## 3. Public interface

Entry point: `repl`.

```lisp
(repl)                              ; enter the REPL loop; returns on
                                    ;   /quit or EOF
(repl :username "grey")             ; customize the user prompt label
(repl :agentname "kimi")            ; customize the agent author label
```

Both `:username` and `:agentname` are optional. They default to
`"user"` and `"agent"` respectively.

## 4. The loop (detailed behavior)

```
loop:
  print the user prompt (with timestamp) to *standard-output*
  flush output
  input := read-line
  if input is "/quit":
    exit loop (return nil)
  if input is empty:
    continue loop (re-prompt)
  else:
    make user message, append to *context*
    send *context* via send-messages → assistant message
    append assistant message to *context*
    render the assistant message
    continue loop
```

Key points:

- **Slash commands are checked before any API call.** No input is
  sent to the API unless it passes the command check. Currently only
  `/quit` is handled inline; general `dispatch-slash-command` is a
  TODO.
- **Empty input is skipped.** Uses `uiop:emptyp` — the user is
  re-prompted without sending anything.
- **`send-messages` is the API boundary.** It takes the full
  `*context*` list and returns the assistant message hash table.
- **`*context*` accumulates across turns.** This is a `defvar` list
  that persists in the image for the session. It is not reset between
  `repl` invocations. The conversation is the running image's state.

## 5. Rendering

### Prompt format

```
username [HH:MM:SS]> _
```

Timestamp is wall-clock local time at the moment the prompt is
displayed (before user input). Author label is the `:username`
parameter or `"user"`.

### Message format

Messages are rendered by `render-message`:

```
author [HH:MM:SS] content
```

- **Author label** is a parameter; falls back to the message's `role`
  field when `nil`.
- **Timestamp** defaults to `(local-time:now)` but can be overridden
  via `:stamp` for testing.
- **Content** is left-trimmed of leading whitespace (some models
  return content with leading spaces).
- **Trailing newline** is included in the output.

`render-message` takes a `stream` argument (passed through to
`format`): `t` for `*standard-output*`, `nil` to return a string.

### Extension point

`render-message` is a single function. Currently all messages render
the same way regardless of role. When `tool` / `tool_result` /
image-mutation roles arrive, a `case`/`cond` dispatch on role is the
intended extension shape — not a `defgeneric`, since messages are
hash tables, not CLOS objects.

## 6. Slash commands

Commands are registered in `*slash-commands*`, an alist of
`("name" . function)`. The infrastructure is in place:

| Function                  | Purpose                                  |
|---------------------------|------------------------------------------|
| `define-slash-command`    | Macro: defines and registers a command   |
| `lookup-slash-command`    | Looks up a command by name               |
| `help-slash-command`      | Returns a command's docstring            |
| `dispatch-slash-command`  | Looks up and calls a command with args   |

Currently registered: `/quit` (returns `:quit`).

**TODO:** The `repl` function currently checks for `/quit` with a
direct `string=` rather than going through `dispatch-slash-command`.
General slash-command dispatch in the loop is a TODO.

## 7. Components

| Piece | File | Responsibility |
|-------|------|----------------|
| `make-message` | `src/gwl-cl-harness.lisp` | Creates a message hash table with role + content |
| `send-messages` | `src/openrouter.lisp` | Backend boundary: message list in, assistant message out |
| `render-message` | `src/repl.lisp` | Message hash table → formatted string with author + timestamp |
| `repl` | `src/repl.lisp` | The loop: prompt → read → dispatch/send → render |
| `*context*` | `src/repl.lisp` | Conversation state (list of message hash tables) |
| Slash command system | `src/repl.lisp` | `define-slash-command`, `lookup-slash-command`, `dispatch-slash-command`, `help-slash-command` |

### Exports

All of the above are exported from `:gwl-cl-harness`.

## 8. Error handling status

**TODO — not yet implemented:**

- EOF on `read-line` (Ctrl-D) — currently unhandled.
- HTTP / API errors — currently propagate unhandled.
- Malformed responses — currently propagate unhandled.

The design intent (per VISION.md) is that the image survives errors
and the loop continues. A `handler-case` around the send + render
step, catching `error` broadly, is the planned approach.

## 9. Testing

Tested pieces (all in `tests/repl.lisp`):

- **`render-message`**: format with author label, fallback to role,
  timestamp injection via `:stamp`, trailing newline, leading
  whitespace trimming, type errors on bad inputs.
- **Slash command system**: `define-slash-command` registration and
  redefinition, `lookup-slash-command` exact match and missing,
  `help-slash-command`, `dispatch-slash-command` with args and error
  on unknown, type-error guards.

The `repl` loop itself is integration-level and not currently
unit-tested (interactive, side-effecty).

## 10. Decisions made

- **D1 — Entry point name:** `repl`, not `start-chat` or `chat`.
  Simple, accurate.
- **D2 — Timestamp library:** `local-time`, already a dependency.
- **D3 — Timestamp format:** `HH:MM:SS` for in-session display.
- **D4 — Conversation state:** `*context*` is a `defvar` list in the
  image. Not reset between `repl` calls. Persistence is not yet
  addressed.
- **D5 — Loop construct:** `loop` (simple form) with `return` to
  exit. Not `do`/`do*` — the turn logic is imperative and belongs in
  the loop body, not in step-forms.

## 11. Forward-compatibility notes

- **Tool dispatch (#3):** the agent loop lives *between*
  `send-messages` and `render-message`. The REPL's inner step
  ("do one agent turn") can be replaced with "the agent loop"
  without touching the REPL's I/O.
- **Slash command expansion:** `/history`, `/tools`, etc. plug into
  the existing `*slash-commands*` alist via `define-slash-command`.
- **Backend swap:** replacing OpenRouter is a local change to
  `send-messages` / `send-request`. The loop never sees the wire
  envelope.
- **Richer rendering:** `render-message` gains role-dispatch cases
  for `tool`, `tool_result`, image-mutation messages. The function
  signature doesn't change.

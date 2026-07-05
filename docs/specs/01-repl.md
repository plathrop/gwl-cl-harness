# Spec: Issue #1 — Minimal REPL Shell

**Status:** Draft for review by the implementer<br/>
**Scope:** Scaffolding-scale. Builds on Layer 0 (no conversation threading yet — that's #2).<br/>
**Author:** Architect → Implementer<br/>

## 1. Goal

A minimal, interactive text REPL the user can drive from a running
Lisp image. The user types a message, hits Enter, the agent responds,
repeat. `/quit` exits. This is the first piece of the long-term
interface surface described in `docs/VISION.md`.

It is deliberately small. Its real job is to **establish the renderer
and the loop shape** so that #2 (conversation threading) and #3 (tool
dispatch loop) slot in without rewriting it.

## 2. Non-goals (explicit)

- **No conversation memory.** Each turn is stateless — same as Layer
  0's `chat`. The REPL calls `send-prompt` fresh each
  turn. Threading is #2.
- **No line-editing library.** Plain `read-line`. Arrow keys /
  backspace / shift-enter are deferred per `docs/DESIGN.md` open
  questions. One line of input = one message; Enter sends.
- **No system prompt.** Layer 0 sends none. System-prompt management is
  Layer 3+.
- **No streaming.** Batch-only, per the settled decisions.
- **No interrupting a hanging HTTP request.** That's a real Layer 2
  feature; out of scope for #1. (See §7 for what we *do* do about a
  hanging call.)

## 3. Public interface

One entry point: `chat-repl`.

```lisp
(chat-repl)                         ; enter the REPL loop; returns on
                                    ;   /quit or EOF
(chat-repl :prompt "you> ")         ; optional, customize the user
                                    ;   prompt string
```

No arguments beyond the optional prompt cosmetics. Keep it callable
with zero args.

## 4. The loop (detailed behavior)

```
loop:
  print the user prompt to *standard-output* (no newline)
  line := read-line (handle EOF → exit, see §7)
  if line is a slash command (starts with "/"):
    dispatch to command handler; if it's /quit, exit loop
    otherwise continue loop
  else:
    render the user message → printed line (see §5)
    send-prompt → assistant message hash table
      (wrap in error handler, see §7)
    render the assistant message → printed line
    continue loop
```

Key points:

- **Both messages render in the live loop.** The user's typed text
  stays visible on the prompt line after Enter (unavoidable with plain
  `read-line`), and `render-message` prints a timestamped `user [...]`
  line below it. That's a mild double-print — the stale typed text
  plus the render — and we accept it for #1. It's the common shape for
  chat CLIs and the simplest honest transcript. (Clearing the typed
  line via ANSI escapes is a later polish; not worth the terminal
  assumption at this stage.)
- **The send-prompt step returns the assistant message hash
  table, not a preformatted string.** This is important and is the
  reason for the small refactor in §6.
- **One turn = one read-line.** Multi-line input is a non-goal for #1.

## 5. Rendering

This is the part that has to survive #2, #3, and #4 unchanged.
Design it as a **renderer with an extension point**, not a hardcoded
two-case formatter.

### Behavior

The assistant (and, later, any stored message) renders as:

```
[HH:MM:SS] <agent>: content
```

- Author label left as a parameter (`"agent"`, later maybe a
  username).
- Timestamp is wall-clock local time at the moment the message is
  *received* (for the assistant) or *sent* (for the user, when
  stored). Format `HH:MM:SS` is enough for in-session display; dates
  are implicit within a session. (If you'd rather log ISO-8601 for
  later replay, that's defensible — see §8 D3.)
- A trailing newline.

### Extension point

Provide a `render-message` (or similar) function that **dispatches on
role**, with a clear place to add cases. For #1 there are exactly two
cases (`user`, `assistant`); but the dispatch must be the kind of
thing you add a case to without surgery. Two acceptable shapes:

- A `case`/`cond` on the role string, with a comment marking where
  `tool` / `tool_result` / image-mutation cases will go.
- A `defgeneric` on a message type — but messages are hash tables, so
  this is awkward without introducing classes. I'd avoid it for now;
  the case form is honest about what we have.

Recommend the `case` form. The principle from `docs/DESIGN.md` applies:
lean on CLOS only when it earns its keep. A case over two string
roles doesn't earn a generic function yet.

### The double-print, acknowledged

With plain `read-line`, the user's typed text stays visible on the
prompt line after Enter is pressed — the terminal doesn't clear it.
`render-message` then prints a timestamped `user [...]` line beneath
it, so the live transcript shows the user's message twice: once as
stale typed text, once as the rendered line. We accept this for #1.
It's the common shape for chat CLIs, the transcript stays honest, and
avoiding it cleanly requires either ANSI escapes (a terminal
assumption, deferred) or not rendering the user message live (which
loses the timestamp on the user side). When #2 lands, `render-message`
for the user role gets called from both the live loop *and* `/history`
/ session-resume paths, with no special-casing.

## 6. Suggested component breakdown

Four pieces, all small:

| Piece | Responsibility |
|-------|----------------|
| **`send-prompt`** | The backend boundary. Takes a prompt string (for #1; a conversation in #2), returns the assistant **message hash table**. The wire envelope (request JSON, response JSON, HTTP, auth) is private to this function and never crosses the boundary. This is a refactor of the existing `chat` — see below. |
| **`message-role` / `message-content`** | Thin accessors over a message hash table. Named home for the "malformed message" validation currently inline in `chat`. |
| **`render-message`** | message hash table + author label → formatted string. The extension point (§5). Takes a *message*, not a response — so it can later render `tool` and image-mutation messages that are constructed in-image, not returned by the API. |
| **`chat-repl` (the loop)** | `read-line` + command dispatch + call `send-prompt` + call `render-message`. |

### The `chat` refactor (important)

The existing `chat` does five things: build message → build request →
call `*chat-request-function*` → extract message → format
`"role: content"`. The formatting step is the renderer's job, and
the REPL needs the *message* (not a preformatted string) so it can
render with timestamp + author.

Split `chat` into `send-prompt` (returns the assistant message hash
table; the response envelope and `response-message` become private
to `send-prompt`) and keep `chat` as a thin wrapper that calls
`send-prompt` and applies the existing `"role: content"` formatting
via `message-role` / `message-content`. The existing
`chat-calls-request-function-and-returns-content` test should
continue to pass after the refactor — that's a good check you did it
right.

### The backend seam (why `send-prompt` returns a message, not a response)

`send-prompt` is the boundary between the harness and the inference
backend. Its contract is **messages in, message out** — the wire
envelope (request/response JSON, headers, provider quirks) is
private to it. This is deliberate: it means swapping backends
(OpenRouter → Anthropic → a local llama.cpp server) is a local change
to one function, not a refactor of every caller. Every caller — the
REPL loop, the future agent loop in #3 — speaks only messages.

This is the pattern that makes "reference implementation people can
swap backends on" cheap later. It is *not* a backend abstraction
(defgeneric on a backend object, a `*backend*` variable) — that earns
its keep only when a second backend exists. For now, one function,
returning canonical domain objects, is the seam. See the "backend
boundaries" design principle in `docs/DESIGN.md`.

### File organization

A new `src/repl.lisp` is the natural home for the loop and
`render-message`. Add it to the `:module "src"` component in
`gwl-cl-harness.asd` after `gwl-cl-harness`. The `send-prompt`
refactor lives in `src/gwl-cl-harness.lisp` (where `chat` is now) and
exports it. Update `package.lisp` exports accordingly.

## 7. Error handling, EOF, and image robustness

This is where `docs/VISION.md`'s "image robustness" commitment starts
biting. The REPL must not die when something signals.

- **EOF on `read-line`** (Ctrl-D, or closed input): treat as `/quit`.
  Print a goodbye line, return from `chat-repl`. Do not error.
- **Empty input** (user just hits Enter): re-prompt. Don't send an
  empty message to the API.
- **HTTP / API errors** from `send-prompt`: catch, print the
  condition to `*error-output*` in a readable form (e.g.
  `"[error] <condition text>"`), and **continue the loop**. Do not
  propagate, do not quit. The user should be able to retry the next
  message.
- **Malformed response** (the existing `response-message` /
  `response-choices` errors): same — catch, print, continue.
- **Hangs**: out of scope to *interrupt* (that's real Layer 2). For
  #1, document the limitation (a hung request will block the REPL
  until it returns or the user kills the image from outside). Don't
  build a timeout; that's a separate piece of work.

Use a single `handler-case` (or `handler-bind`) around the
send-prompt + render steps. Catch `error` broadly for #1; we can
narrow later. This is the honest version of "the image survives the
agent doing something that signals" — which, under the no-guardrails
posture, is not optional.

## 8. Decisions for you to make (with my lean)

- **D1 — Naming collision with `chat`.** Resolved: `chat-repl` is the
  entry point; `chat` stays the Layer-0 one-shot. The existing
  `chat` contract and test remain as-is. (This resolves the "what
  does `chat` become?" open question in `docs/DESIGN.md` — move it to
  `docs/DECISION_LOG.md` once the spec lands.)

- **D2 — Timestamp library.** Built-in `get-decoded-time` (no new dep)
  vs `local-time` (mature, formats nicely, timezone-aware). For #1,
  `get-decoded-time` + a small formatter is fine and avoids a dep. If
  you anticipate timezone handling or richer formatting soon,
  `local-time` is the standard choice.
  **Lean:** built-in for now; add `local-time` only when it earns its
  keep. Reference-impl minimalism.

- **D3 — Timestamp format.** `HH:MM:SS` (in-session, my lean) vs
  ISO-8601 (loggable, replayable). If you want REPL output to double
  as a session log, ISO-8601 is more honest. Trade-off is readability.
  **Lean:** `HH:MM:SS` in the live renderer; if/when we add a session
  log file, that's where ISO-8601 goes. Different audiences, different
  formats.

- **D4 — Where commands live.** A `cond` inline in the loop, or a
  small command table (alist of `"/cmd" . handler-fn`)? For #1 with
  one command, `cond` is fine. But a table is barely more code and
  makes `/help`, `/clear`, `/history` (#2) trivial to add.
  **Lean:** small command table. It's scaffolding-scale and it pays
  off the moment #2 wants `/history`. If you'd rather start with
  `cond` and extract the table when the second command appears, that's
  also fine — just don't design the loop in a way that hardcodes
  `/quit`.

## 9. Testing strategy

The loop is integration-level and not worth automating for #1
(interactive, side-effecty). But two pieces are cleanly unit-testable:

- **`render-message`**: given a message hash table and an author label,
  produces the expected formatted string with role, timestamp, and
  content. Timestamp is the awkward bit (it's "now") — either inject a
  clock function (`*now-function*`, like `*chat-request-function*`)
  so tests can fix the time, or test the format with a regex /
  substring check that ignores the timestamp. I'd do the
  clock-function approach for cleanliness.
- **Command dispatch**: `/quit` exits the loop; unknown `/foo` is
  handled gracefully (printed error, continue). Testable by driving
  the loop with a stream of inputs and checking it returns /
  continues. This borders on integration but is small.

`send-prompt` already has the `chat` test covering the
request-function indirection; after the refactor, that test should
still pass (it asserts the `"role: content"` contract on `chat`), and
a new test can assert `send-prompt` returns the message hash
table. Both are mine to write if you want.

## 10. Acceptance criteria

#1 is done when:

1. `(chat-repl)` drops into a prompt; typing a message + Enter
   produces an agent response with author label and timestamp;
   subsequent turns work.
2. `/quit` exits cleanly, printing a goodbye line.
3. EOF (Ctrl-D) exits cleanly the same way.
4. An HTTP error or malformed response is printed as an error line
   and the loop continues — verified by pointing
   `*chat-request-function*` at a handler that signals.
5. Empty input is re-prompted, not sent.
6. The `chat` refactor leaves the existing `chat` test green
   (`send-prompt` returns a message; `chat` wraps it with the
   `"role: content"` formatting).
7. `./bin/run-tests` is green, and the new tests from §9 pass.
8. The renderer is a single function with a role-dispatch extension
   point — not inline formatting in the loop.

## 11. Forward-compatibility notes (how this sets up #2–#4)

- **#2 (conversation threading):** the loop's "render the user
  message" step becomes "append the user message to the conversation,
  then render." `send-prompt`'s argument changes from a single prompt
  string to a conversation (list of messages); its return contract
  (assistant message) does not. Design `send-prompt` so the argument
  shape can widen without changing the return shape — for #1 it takes
  a string, for #2 a conversation, in both cases it returns a message.
- **#3 (tool dispatch):** the agent loop lives *between* `send-prompt`
  and `render-message` — send, inspect the returned message for
  `tool_calls`, dispatch, append, repeat. The REPL loop stays the
  outer shell. Keep the REPL's inner step as "do one agent turn" (a
  function), so #3 can replace "one turn" with "the agent loop"
  without touching the REPL's I/O. `tool_calls` is part of the
  *message* shape (`choices[0].message.tool_calls` in OpenAI's
  envelope), not the response envelope — so `send-prompt` returning a
  message is consistent with what #3 needs.
- **#4 (eval-in-image):** the renderer's role-dispatch will gain
  `tool` and image-mutation cases. That's the extension point in §5,
  and it works precisely because `render-message` takes a message, not
  a response — tool and image-mutation messages are constructed
  in-image, not returned by the API.
- **Backend swap (future):** replacing OpenRouter with another backend
  is a local change to `send-prompt`. The loop never sees the wire
  envelope. When we eventually define our own message type (rather than
  the OpenAI-shape hash table), `send-prompt`'s translation layer
  absorbs the change; callers keep speaking "message." Known future
  need not yet handled: **usage metadata** (token counts). When we
  need it, extend `send-prompt` to return `(values message
  usage-metadata)` — a backward-compatible widening. Do *not* widen
  the return to the raw response envelope in order to get at usage;
  that would perforate the seam.
- **Slash command table (D4):** `/history` (#2) and `/tools` (#3)
  will plug in here.

# Design

This document captures the architecture, the incremental build plan,
and the open questions for gwl-cl-harness. For *why* this project
exists and where it's headed, see [VISION.md](VISION.md). For specific
choices already made and their rationale, see
[DECISION_LOG.md](DECISION_LOG.md).

## Architecture

### Core loop

An agent is fundamentally a loop:

1. **Compose** a message list (system prompt + conversation history)
2. **Call** the OpenRouter chat completions endpoint
3. **Parse** the response -- either a plain assistant message or one
   or more tool-call requests
4. **Dispatch** any tool calls, collecting results
5. **Append** assistant message + tool results to the conversation
6. **Repeat** from (1) until the model produces a final (non-tool-call)
   response, or a stop condition is met

### Key components

| Component           | Responsibility                                       |
|---------------------|------------------------------------------------------|
| **HTTP client**     | POST to chat-completions (OpenRouter)                |
| **JSON codec**      | Encode requests, decode responses (jzon)             |
| **Conversation**    | Ordered list of message hash tables                  |
| **Tool registry**   | Name -> (schema, handler-fn) mapping                |
| **Agent loop**      | Orchestrates the above into the run loop             |
| **REPL**            | Interactive prompt with editing, interrupt, /quit    |

### Design principles

- Keep it small. One file is fine until it isn't.
- Lean on CLOS/conditions only when they earn their keep.
- Expose internals for REPL exploration -- no unnecessary encapsulation.
- Conversation history is just a list; tools are just an alist.
- **The tool registry is the self-modification seam.** Tools are CL
  functions registered at runtime; design the registry so that
  "the agent defines a new tool" is just "the agent calls
  `register-tool`" (or evaluates a `deftool` form), not a special
  mechanism. Build the *bed* for self-modification now; build the
  self-modification *features* later, once Layer 1 exists.
- **Separate the loop from rendering.** The agent loop (request ->
  parse -> dispatch -> append -> repeat) and the renderer (`"role:
  content"` printing) are distinct concerns. `chat` is currently a
  Layer-0 placeholder that conflates them; Layer 1 is where they
  fork. Design the renderer so it can later render tool calls, tool
  results, and image mutations, not just two chat roles.
- **Backend boundaries return canonical domain objects, not wire
  envelopes.** The function that talks to an external service returns
  objects in the harness's own shape (messages, conversations); the
  wire envelope (request JSON, response JSON, headers, provider quirks)
  is private to that function and never crosses the boundary. This
  makes swapping the backend (OpenRouter -> Anthropic -> a local
  server) a local change to one function, not a refactor of every
  caller. Today, `send-prompt` is that boundary: messages in, message
  out. A backend abstraction (defgeneric on a backend object, a
  `*backend*` variable) earns its keep only when a second backend
  exists; don't build it speculatively.
- **Define our own message type only when it earns its keep.** For
  now, messages are hash tables in the OpenAI chat-completions shape,
  which is the de facto standard and what jzon hands us. Adopting that
  shape gets us moving without a bespoke message design. Future needs
  (timestamps on messages, author labels beyond role, provenance,
  message ids for branching) will likely justify a real message type;
  when that happens, `send-prompt`'s translation layer absorbs the
  change and callers keep speaking "message." The seam is what makes
  that a local change later.

## Build plan (layers)

The layers are the *shape* of the system -- each one is a real
subsystem boundary, not just a milestone. Early layers are scaffolding
for shape and will be revisited as the project moves toward
reference quality.

### Layer 0 -- Single-shot API call  [done]
- POST to OpenRouter `/chat/completions`, get a response back
- JSON round-trip with jzon
- One function: give it a prompt string, get an answer string
- No tools, no loop, no REPL -- just proof of life

### Layer 1 -- Conversation + agent loop  [next]
- Maintain a message list across turns
- Detect `tool_calls` in the response
- Dispatch tool calls via a simple alist registry
- Loop until the model gives a final text response

### Layer 2 -- Interactive REPL
- Prompt loop: read user input, send to agent, print response
- `/quit` command to exit
- Interrupt support (cancel a hanging HTTP request)
- Basic line editing (arrow keys, backspace work correctly)
- Enter inserts newline; shift-enter sends the prompt

### Layer 3+ -- Future
- Streaming responses
- Richer tool set
- Error/retry with CL conditions
- System prompt management
- The first self-modification-adjacent tool (e.g. `eval-in-image`),
  gating nothing (see VISION.md security posture)

## Sequencing

The recommended path into Layer 1 and beyond:

1. **Minimal REPL shell** -- `read-line`, `/quit`, user/agent
   rendering with timestamps. Scaffolding-scale, motivating, and
   surfaces the next need immediately.
2. **Conversation threading** -- append/persist messages across
   turns; the REPL immediately demands this the moment a follow-up
   message is sent.
3. **Tool registry + `tool_calls` detection + dispatch loop** -- the
   Layer 1 core.
4. **The first self-modification-adjacent tool** (e.g.
   `eval-in-image`) -- the first taste of the long-term vision, and
   the moment the project becomes something other than "another chat
   client."

Steps 1-2 are tightly coupled and could be one chunk. Step 3 is the
real Layer 1 work. Step 4 is where it gets fun.

## Open questions

These are unresolved. They live here until they're decided, at which
point they move to DECISION_LOG.md.

- **Line editing library?** `cl-readline` (wraps GNU readline),
  `linedit`, or raw terminal handling? Shift-enter detection requires
  terminal-level input handling -- readline doesn't distinguish
  shift-enter from enter by default. *Decision deferred; the initial
  REPL should use plain `read-line` so this question doesn't block
  the interface.*
- **Error/retry strategy.** CL conditions, or keep it simpler? Note:
  image robustness (surviving a signaled condition during
  agent-evaluated code) is *not* optional under the no-guardrails
  posture -- see VISION.md. The question is the mechanism, not
  whether to have one.
- **Image vs source reconciliation.** With no execution gating, the
  agent can drift the running image arbitrarily far from the on-disk
  source. How (or whether) to reconcile -- save-lisp-and-die
  workflows, a changelog of mutations, explicit "persist tool"
  commands, or nothing -- is open. The no-guardrails decision makes
  this *more* pressing, not less.
- **Conversation persistence.** Does the conversation live only in
  the image (lost on restart), or is it serialized? If serialized,
  where, and in what format?
- **What does `chat` become?** It's currently a Layer-0 placeholder.
  Options: keep it as a one-shot convenience; have a new `run-agent`
  / `agent-loop` own the multi-turn case; let the REPL wrap one of
  them. Names not final; the separation is the real decision.
- **`make-message` extension for tool messages.** The `tool` role has
  a different shape (`{role:"tool", tool_call_id, content}`) than
  `make-message` currently produces. Extend `make-message` or add a
  parallel `make-tool-result-message`?

## Current status

- [x] Project skeleton (ASDF system, package, qlot)
- [x] Test harness wired (FiveAM + ASDF test-op)
- [x] Layer 0: single-shot API call (32 checks passing)
- [ ] Layer 1: conversation threading + tool dispatch + agent loop
- [ ] Layer 2: interactive REPL

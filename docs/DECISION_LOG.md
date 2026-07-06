# Decision Log

A chronological record of decisions that have been made, with
rationale. Open (undecided) questions live in
[DESIGN.md](DESIGN.md#open-questions); once decided, they move here.

Format: each entry has a date, the decision, status, and rationale.
Alternatives are noted where they were considered.

---

## 2026-06-28 -- Provider: OpenRouter

**Decision.** Use OpenRouter (OpenAI-compatible API) as the model
provider.

**Status.** Accepted.

**Rationale.** OpenAI-compatible chat-completions shape is the de
facto standard; OpenRouter gives access to many models behind one
endpoint and one auth mechanism.

---

## 2026-06-28 -- Auth: `OPENROUTER_API_KEY` environment variable

**Decision.** Read the API key from the `OPENROUTER_API_KEY`
environment variable.

**Status.** Accepted.

**Rationale.** Environment variables are the simplest non-secret-in-
source auth mechanism and work across deployment environments.

**Note.** There is an open TODO in `src/gwl-cl-harness.lisp` to fetch
the key via a function (re-reading the env each call early on, with
room for other backends later). The mechanism is the env var; the
access pattern is still being settled.

---

## 2026-06-28 -- JSON library: `com.inuoe.jzon`

**Decision.** Use `com.inuoe.jzon` for JSON encoding and decoding.

**Status.** Accepted.

**Rationale.** jzon decodes JSON objects to hash tables with `equal`
test, which maps cleanly onto the OpenAI chat-completions request and
response shapes without defining CLOS classes for every wire object.

---

## 2026-06-28 -- HTTP client: Dexador

**Decision.** Use Dexador as the HTTP client.

**Status.** Accepted.

**Rationale.** Standard, capable CL HTTP client; handles the POST +
headers + body needs of the chat-completions endpoint.

---

## 2026-06-28 -- Data representation: hash tables throughout

**Decision.** Represent all wire objects (messages, requests,
responses) as hash tables, not CLOS classes or alists/plists.

**Status.** Accepted.

**Rationale.** jzon hands us hash tables on decode; round-tripping
without a translation layer keeps the code small and the wire shape
legible. Matches the design principle of avoiding encapsulation that
doesn't earn its keep.

---

## 2026-06-28 -- Streaming: no, batch-only for v0

**Decision.** v0 is batch-only. No streaming responses.

**Status.** Accepted.

**Rationale.** Streaming complicates the loop and the renderer. Get
the shape of the agent loop right with batch responses first;
streaming is a Layer 3+ concern.

---

## 2026-06-28 -- Build/deps: ASDF + qlot

**Decision.** Use ASDF for system definition and qlot for dependency
management.

**Status.** Accepted.

**Rationale.** Standard CL tooling. qlot keeps dependencies local to
the project and reproducible via `qlfile.lock`.

---

## 2026-07-03 -- Layer 0 validated

**Decision.** The single-shot API path (Layer 0) is complete and
covered by tests (32 checks passing).

**Status.** Accepted / done.

**Rationale / notes.** `make-message`, `build-request`, `send-request`,
`response-id` / `response-choices` / `response-message`, and the
`chat` driver are wired and tested. `chat` is explicitly a placeholder
pending separation of the loop from rendering (see DESIGN.md).

---

## 2026-07-05 -- Project reframed: reference implementation, not toy

**Decision.** gwl-cl-harness is a **reference implementation** of a
tool-using LLM agent harness, not a toy. The long-term vision is an
agent that self-modifies the running Lisp image. See
[VISION.md](VISION.md).

**Status.** Accepted.

**Rationale.** As the project took shape it became clear the
interesting and differentiating lever is CL's image-based, homoiconic
development model applied to *the agent itself* -- not just "another
harness." Reframing informs interface design (the renderer must grow
to show image mutations), tool-registry design (tools are CL
functions registered at runtime), and error handling (image
robustness is load-bearing under self-modification).

**Effect on plan.** Layers 0-2 remain the right *shape*; what changes
is that the tool registry is now understood as the self-modification
seam and must be designed to admit runtime registration by the agent,
not just enumerated at startup.

---

## 2026-07-05 -- No in-process execution guardrails

**Decision.** The project will **not** implement in-process
guardrails around arbitrary code execution: no confirmation prompts
before evaluation, no sandbox package, no opt-in flags for running
model-generated code.

**Status.** Accepted.

**Rationale.** An agent that can run *any* code is not "safe" in any
meaningful sense. In-process guardrails (confirmation prompts, sandbox
packages, opt-in flags) are theater that a self-modifying agent
defeats trivially -- e.g. by redefining the confirmation function
itself. Pretending otherwise gives false confidence. The honest
model is the Unix one: the process runs with the permissions of its
environment, and isolation is enforced by the operating environment
(containers, VMs, separate user accounts, capability-restricted
runtimes), not by code inside the agent's image. The project will be
explicit with users about this responsibility.

**Scope.** This decision is specifically about **execution gating**
-- preventing or prompting-before the agent runs code. It does *not*
dispense with two adjacent concerns that are not guardrails:

- **Image robustness.** When the agent's code signals a condition,
  the image should survive and the loop should continue. That is
  robustness, not safety theater, and remains a goal.
- **Observability.** Making the agent's actions legible (what it
  evaluated, what it redefined, what it returned) so a user can
  understand what happened. That is transparency, not a guardrail,
  and remains a goal.

**Alternatives considered.**

- *Confirmation prompts before evaluation.* Rejected as defeatable
  theater, per above.
- *A sandbox package restricting which symbols may be called.*
  Rejected: a self-modifying agent can redefine the sandbox or
  escape via any unrestricted function; the resulting "safety" is
  illusory and the sandbox is real complexity.
- *Opt-in flag for code execution.* Rejected for the same reason:
  once opted in, nothing the flag gates is actually prevented.

**Effect on open questions.** Sharpens *image vs source
reconciliation* (DESIGN.md) -- with no gating, the agent can drift the
running image arbitrarily far from on-disk source, and that becomes
the user's problem to think about (likely via save-image workflows
or a mutation log), not something the harness prevents.

---

## 2026-07-05 -- Backend boundaries return canonical domain objects

**Decision.** The function that talks to an external service
returns objects in the harness's own shape (messages, conversations),
not the wire envelope of the service it talked to. The wire envelope
(request JSON, response JSON, headers, provider quirks) is private to
that function and never crosses the boundary.

**Status.** Accepted.

**Rationale.** This is what makes swapping the backend (OpenRouter ->
Anthropic -> a local server) a local change to one function rather than
a refactor of every caller. If the boundary function returns the raw
response, every caller -- the REPL loop, the future agent loop in #3,
anything built on top of the harness -- has to know the response
shape, and a backend swap forces a rewrite of all of them. Returning
a canonical domain object means callers speak only the harness's
shape; the backend is a private detail.

Concretely: `send-prompt` (in `src/openrouter.lisp`) takes a prompt
string (for #1; a conversation in #2) and returns the assistant
*message* hash table. `response-message` and the rest of the
response-envelope accessors are internal helpers of `send-prompt`,
not called by the loop. The OpenAI/OpenRouter message shape is
adopted as the canonical message shape for now (de facto standard,
what jzon hands us); a future harness-defined message type would be
absorbed by `send-prompt`'s translation layer, not by callers.

**Scope.** This is a principle, not a backend abstraction. It does
*not* mandate a `defgeneric` on a backend object or a `*backend*`
variable -- those earn their keep only when a second backend exists.
For now, one function returning canonical objects is the seam. The
principle generalizes to any external-service boundary in the harness.

**Known future need.** Usage metadata (token counts, etc.) is a real
future requirement that lives on the response envelope, not the
message. When needed, extend `send-prompt` to return `(values message
usage-metadata)` -- a backward-compatible widening -- rather than
widening the return to the raw response envelope. The latter would
perforate the seam.

---

## 2026-07-05 -- `chat` becomes `send-prompt`; REPL entry point is
`start-chat`

**Decision.** The Layer-0 `chat` function is removed. Its send
pipeline becomes `send-prompt` (returning the assistant message, per
the backend-boundary decision above); its `"role: content"`
formatting becomes the renderer's job (to be written in `src/repl.lisp`
for #1). The interactive REPL entry point is `start-chat`.

**Status.** Accepted.

**Rationale.** `chat` was explicitly a Layer-0 placeholder that
conflated the send pipeline with rendering (recorded as a TODO in the
source and in the Layer-0-validated decision above). The split
enacts the "separate the loop from rendering" principle in
`docs/DESIGN.md`. `chat`'s old contract (string in, formatted string
out) is preserved temporarily by the existing test until the #1 test
rewrite; that test now asserts `send-prompt` returns a message hash
table.

**On the name `start-chat`.** The `start-` prefix is a verb,
matching CL convention for entry points that take over the thread
(`start-server`, `start-app`): `start-chat` blocks on `read-line`
until `/quit`. Considered `chat-repl` (noun); rejected because the
function's defining property is the action of entering the loop, not
the identity of being a REPL.

**Resolves.** The "what does `chat` become?" open question in
`docs/DESIGN.md`.

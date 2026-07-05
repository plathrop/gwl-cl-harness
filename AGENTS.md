# gwl-cl-harness -- Agent Notes

## Project Overview

A minimal LLM agent harness written in Common Lisp. The goal is to
explore the core mechanics of tool-using LLM agents with the smallest
possible surface area, leaning on CL's interactive development style
(REPL-driven, image-based, incremental).

## Settled Decisions

- **Provider**: OpenRouter (OpenAI-compatible API)
- **Auth**: `OPENROUTER_API_KEY` environment variable
- **JSON library**: `com.inuoe.jzon`
- **HTTP client**: Dexador
- **Data representation**: Hash tables throughout (what jzon gives us)
- **Streaming**: No. Batch-only for v0.
- **Build/deps**: ASDF + qlot

## Agent Working Agreement

The human is implementing the main application code themselves, as a
learning exercise.  When asked a question or for advice:

- **Do not** write full implementations of the main codebase
  (`src/`, the agent loop, HTTP client, REPL, etc.).  Discuss
  approaches, sketch small snippets to illustrate a point, point at
  relevant library functions, but leave the actual code to the human.
- **Tests and scaffolding are fair game.**  Writing tests, test
  fixtures, ASDF plumbing, `bin/` scripts, and similar throwaway/
  support code is welcome.
- Prefer explaining *why* and *how* over handing over a finished
  block.  If unsure whether something counts as "main code" or
  "scaffolding," ask.

## Architecture

### Core Loop

An agent is fundamentally a loop:

1. **Compose** a message list (system prompt + conversation history)
2. **Call** the OpenRouter chat completions endpoint
3. **Parse** the response -- either a plain assistant message or one or
   more tool-call requests
4. **Dispatch** any tool calls, collecting results
5. **Append** assistant message + tool results to the conversation
6. **Repeat** from (1) until the model produces a final (non-tool-call)
   response, or a stop condition is met

### Key Components

| Component           | Responsibility                                    |
|---------------------|---------------------------------------------------|
| **HTTP client**     | POST to chat-completions (OpenRouter)             |
| **JSON codec**      | Encode requests, decode responses (jzon)          |
| **Conversation**    | Ordered list of message hash tables               |
| **Tool registry**   | Name -> (schema, handler-fn) mapping              |
| **Agent loop**      | Orchestrates the above into the run loop          |
| **REPL**            | Interactive prompt with editing, interrupt, /quit  |

### Design Principles

- Keep it small. One file is fine until it isn't.
- Lean on CLOS/conditions only when they earn their keep.
- Expose internals for REPL exploration -- no unnecessary encapsulation.
- Conversation history is just a list; tools are just an alist.

## Build Plan (Layers)

### Layer 0 -- Single-shot API call
- POST to OpenRouter `/chat/completions`, get a response back
- JSON round-trip with jzon
- One function: give it a prompt string, get an answer string
- No tools, no loop, no REPL -- just proof of life

### Layer 1 -- Conversation + agent loop
- Maintain a message list across turns
- Detect tool_calls in the response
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

## Development Setup

### Loading the project

`dev.lisp` provides a `dev:load-project` helper that wraps
`asdf:load-system` in a `handler-bind` to muffle SBCL redefinition
warnings.  Dexador depends on a versioned UIOP which may be newer
than SBCL's bundled copy; ASDF upgrades UIOP in-place (safe, by
design) but SBCL warns on every redefined function.

From Sly:

```lisp
(load "dev.lisp")
(dev:load-project)
```

### Emacs / Sly configuration

Sly is configured to use qlot via a custom `sly-lisp-implementations`
entry.  **Do not** use `sly-quicklisp` -- it conflicts with qlot's
own Quicklisp/ASDF setup and causes duplicate UIOP loads.

```elisp
(use-package sly
  :config
  (add-to-list 'sly-lisp-implementations '(qlot ("qlot" "exec" "sbcl"))))
```

### .sbclrc

The system-wide `~/.sbclrc` guards Quicklisp loading so it is skipped
under qlot (which manages its own Quicklisp environment):

```lisp
#-quicklisp
(unless (sb-ext:posix-getenv "QLOT_HOME")
  (let ((quicklisp-init (merge-pathnames "quicklisp/setup.lisp"
                                         (user-homedir-pathname))))
    (when (probe-file quicklisp-init)
      (load quicklisp-init))))
```

## Running Tests

Tests live in the `#:gwl-cl-harness/tests` ASDF system and use FiveAM.

From the shell:

```console
qlot exec sbcl --eval '(asdf:test-system :gwl-cl-harness/tests)' --eval '(quit)'
```

Or with the shorter delegation through the main system:

```console
qlot exec sbcl --eval '(asdf:test-system :gwl-cl-harness)' --eval '(quit)'
```

For concise CI-style output (no SBCL/ASDF chatter, no debugger on failure):

```console
./bin/run-tests
```

`./bin/run-tests` exits with `0` on success and `1` on failure.

From a running REPL:

```lisp
(asdf:test-system 'gwl-cl-harness/tests)
```

## Status

- [x] Project skeleton (ASDF system, package, qlot)
- [x] Test harness wired (FiveAM + ASDF test-op)
- [x] Layer 0: single-shot API call
- [ ] Layer 1: conversation threading + tool dispatch + agent loop
- [ ] Layer 2: interactive REPL

## CL Gotchas / Notes

- **`#'function` vs `'symbol` for indirection variables**: `#'foo`
  resolves at load time and errors if `foo` isn't yet defined.
  Use `'foo` (the symbol) for variables like `*chat-request-function*`
  so the lookup happens at call time via `funcall`.
- **`defconstant` with non-EQL values**: `defconstant` requires the
  new value to be `eql` to the old on re-evaluation.  Lists and
  strings fail this.  Use `defparameter` with `+plus-convention+`
  naming for compound "constants".
- **UIOP redefinition warnings**: Dexador depends on
  `(:version "uiop" "3.1.1")`.  When qlot's Quicklisp dist has a
  newer UIOP than SBCL's bundled copy, ASDF upgrades UIOP in-place,
  producing hundreds of harmless warnings.  `dev.lisp` wraps
  `load-system` in a `handler-bind` to muffle these.

## Open Questions

- Line editing library? `cl-readline` (wraps GNU readline),
  `linedit`, or raw terminal handling?
  Shift-enter detection requires terminal-level input handling --
  readline doesn't distinguish shift-enter from enter by default.
- Error/retry strategy: CL conditions, or keep it simpler?

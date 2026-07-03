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

## Running Tests

Tests live in the `#:gwl-cl-harness/tests` ASDF system and use FiveAM.

From the shell:

```console
qlot exec ros run -- --eval '(asdf:test-system :gwl-cl-harness/tests)' --quit
```

Or with the shorter delegation through the main system:

```console
qlot exec ros run -- --eval '(asdf:test-system :gwl-cl-harness)' --quit
```

From a running REPL:

```lisp
(asdf:test-system 'gwl-cl-harness/tests)
```

## Status

- [x] Project skeleton (ASDF system, package, qlot)
- [x] Test harness wired (FiveAM + ASDF test-op)
- [ ] Layer 0: single-shot API call
- [ ] Layer 1: conversation threading + tool dispatch + agent loop
- [ ] Layer 2: interactive REPL

## Open Questions

- Line editing library? `cl-readline` (wraps GNU readline),
  `linedit`, or raw terminal handling?
  Shift-enter detection requires terminal-level input handling --
  readline doesn't distinguish shift-enter from enter by default.
- Error/retry strategy: CL conditions, or keep it simpler?

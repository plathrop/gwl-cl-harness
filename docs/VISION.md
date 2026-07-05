# Vision

## What this is

gwl-cl-harness is a **reference implementation** of a tool-using LLM
agent harness, written in Common Lisp. It is not a toy. The goal is
an implementation clear enough that someone reading it can understand
the core mechanics of a tool-using agent, and complete enough that
those mechanics hold up under real use.

## The north star

The defining feature -- the thing that makes this project worth
building in CL rather than any other language -- is a **self-modifying
agent running in a live Lisp image.**

> The running Lisp image *is* the agent's state, and that state is
> itself mutable by the agent.

In a conventional harness, "tools" are an enumerated set of functions
the agent may call, fixed at startup. Here, tools are just CL
functions, registered at runtime from the image -- which means the
agent can define new tools, redefine existing ones, and reshape its
own capabilities mid-conversation by evaluating code in the same
image it runs in. Code and data are the same substance (homoiconicity),
redefinitions take effect immediately (image-based development), and
the REPL is the natural surface for all of it.

That is the lever CL gives this project that no other language does.
Everything in the design should be evaluated against whether it
makes that lever more or less reachable.

## Why Common Lisp

- **Image-based development.** State lives in a running image, not
  reconstructed from disk on every start. The conversation, the tool
  registry, and any runtime redefinitions coexist as live state.
- **Homoiconicity.** Model-generated code is data the agent can
  construct, inspect, and evaluate with the same machinery that runs
  the harness itself. There is no separate "code generation +
  execution" subsystem.
- **Runtime redefinition.** Functions, packages, and slots can be
  redefined while the image keeps running. This is not a hack; it is
  the intended development model, and it is exactly what makes
  self-modification natural rather than bolted-on.
- **The REPL.** Interactive, incremental development is the native
  style. The harness and the agent share an interface paradigm.

## Short-term vs long-term interface

**Short term:** a minimal text REPL. A user prompt for typing, editing,
and sending messages; messages rendered with an author label and a
timestamp (`user`/`agent`, or a username once one exists). A slash
command (`/quit`) to exit. Started by a function call (`start-chat`
or simply `chat`).

**Long term:** the interface must eventually render more than chat
turns. A self-modifying agent takes actions in the image -- defining
tools, redefining functions, evaluating code -- and the user needs to
*see* those actions, not just the conversational surface of them. The
short-term renderer should be designed so it can grow to render tool
calls, tool results, and image mutations, not just `user`/`agent`
text. Build the simple version now; do not paint the renderer into a
corner where it only knows two roles.

## Security posture

This project does **not** guard against arbitrary code execution,
and will not pretend to. There is no meaningful sense in which an
agent that can run *any* code is "safe"; in-process guardrails
(confirmation prompts, sandbox packages, opt-in flags before
evaluation) are theater that a self-modifying agent can trivially
defeat by redefining the guardrail itself.

Instead, the project is explicit with users:

> This is a self-modifying agent. It runs with the permissions of the
> environment you deploy it in. There are robust, well-hardened ways
> to isolate running processes (containers, VMs, separate user
> accounts, capability-restricted runtimes). Use those.

Isolation is a deployment-time responsibility, enforced by the
operating environment, not by code running inside the agent's image.

This decision is scoped to **execution gating** -- preventing or
prompting-before the agent runs code. It does *not* dispense with two
adjacent concerns that are not guardrails:

- **Image robustness.** When the agent's code signals a condition, the
  image should survive and the loop should continue, not crash.
  That is robustness, not safety theater.
- **Observability.** Making the agent's actions legible (what it
  evaluated, what it redefined, what it returned) so a user can
  understand what happened. That is transparency, not a guardrail.

## What this project is not

- Not a sandboxed or "safe" agent. See the security posture above.
- Not a chat client. Chat is the surface; the live, self-modifiable
  image is the substance.
- Not a framework. It is a single, readable reference implementation,
  not a library of abstractions for building your own harness.

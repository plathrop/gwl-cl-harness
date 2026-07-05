# gwl-cl-harness -- Agent Notes

> **This file is instructions for agents** operating in this repo.
> For project vision, architecture, and decisions, see the
> [`docs/`](docs/) directory:
>
> - [docs/VISION.md](docs/VISION.md) -- what this is and where it's headed
> - [docs/DESIGN.md](docs/DESIGN.md) -- architecture, build plan, open questions, status
> - [docs/DECISION_LOG.md](docs/DECISION_LOG.md) -- settled decisions and their rationale
>
> Read [docs/VISION.md](docs/VISION.md) and [docs/DESIGN.md](docs/DESIGN.md)
> before working on the main codebase.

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

## Task Tracking

This repo uses [Chainlink](https://github.com/dollspace-gay/chainlink)
for issue and session tracking only. State lives in `.chainlink/` (a
single SQLite file, `issues.db`). Chainlink's context-injection
machinery (`.claude/` hooks, `.mcp.json`, `.chainlink/rules/`,
`hook-config.json`) was removed -- we use it purely as a tracker and
for session/breadcrumb memory across context boundaries, not for
prompt injection. Coding conventions live in AGENTS.md and
`docs/DESIGN.md`, managed by hand.

Core workflow:

```console
chainlink session start                # begin a work session
chainlink session work <id>            # set the active issue
chainlink session action "breadcrumb"  # record context (survives
                                       #   context compression)
chainlink session end --notes "..."    # end with handoff notes
chainlink list                         # open issues
chainlink create "Title" -p high       # new issue
chainlink close <id>                   # close when done
```

## Current Status

See [docs/DESIGN.md](docs/DESIGN.md#current-status) for the layer
checklist.  In short: Layer 0 done and tested; Layer 1 (conversation +
tool dispatch + agent loop) is next.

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

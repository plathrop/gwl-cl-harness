;;;; dev.lisp -- Development helpers, load from the REPL.
;;;;
;;;; Usage from Sly:
;;;;   (load "dev.lisp")
;;;;   (dev:load-project)

(defpackage #:dev
  (:use #:cl)
  (:export #:load-project))

(in-package #:dev)

(defun load-project ()
  "Load the gwl-cl-harness system, muffling UIOP upgrade noise.
Dexador depends on a versioned UIOP which may be newer than SBCL's
bundled copy.  ASDF upgrades UIOP in-place (safe, by design) but
SBCL warns on every redefined function.  This wraps the load in a
handler-bind to keep the REPL clean."
  (handler-bind (#+sbcl (sb-kernel:redefinition-warning #'muffle-warning))
    (asdf:load-system :gwl-cl-harness)))

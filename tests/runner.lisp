;;;; tests/runner.lisp
;;;; Helper loaded by bin/run-tests.
;;;; Keeps the shell-side wrapper small and lets us control FiveAM/SBCL
;;;; verbosity programmatically.

#+sbcl (declaim (sb-ext:muffle-conditions style-warning))

(defpackage #:gwl-cl-harness/tests/runner
  (:use #:cl)
  (:export #:run-tests))

(in-package #:gwl-cl-harness/tests/runner)

(defun run-tests ()
  "Run the harness test suite.

Returns T if all tests pass, NIL otherwise. Prints test names and a
final summary; suppresses compiler/ASDF noise."
  ;; :silent t suppresses qlot/quicklisp progress messages.
  (ql:quickload :gwl-cl-harness/tests :silent t)
  (let ((fiveam:*test-dribble* *standard-output*)
        (fiveam:*print-names* t)
        (fiveam:*on-error* nil)
        (fiveam:*on-failure* nil)
        (suite (uiop:find-symbol* 'harness-suite :gwl-cl-harness/tests)))
    ;; run! explains details and returns T when everything passes.
    (fiveam:run! suite)))

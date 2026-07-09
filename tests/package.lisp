;;;; tests/package.lisp

(defpackage #:gwl-cl-harness/tests
  (:use #:cl
        #:fiveam
        #:gwl-cl-harness)
  (:local-nicknames (#:time #:local-time)))

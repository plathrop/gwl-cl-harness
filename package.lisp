;;;; package.lisp

(defpackage #:gwl-cl-harness
  (:use #:cl)
  (:local-nicknames (#:jzon #:com.inuoe.jzon))
  (:export #:make-message
           #:build-request
           #:extract-content
           #:chat
           #:*model*
           #:*chat-request-function*))

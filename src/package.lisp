;;;; package.lisp

(defpackage #:gwl-cl-harness
  (:use #:cl)
  (:local-nicknames (#:jzon #:com.inuoe.jzon))
  (:export
   #:*api-key*
   #:*api-request-function*
   #:*model*
   #:build-request
   #:make-message
   #:response-choices
   #:response-id
   #:response-message
   #:send-prompt
   #:send-request))

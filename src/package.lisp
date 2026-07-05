;;;; package.lisp

(defpackage #:gwl-cl-harness
  (:use #:cl)
  (:local-nicknames (#:jzon #:com.inuoe.jzon))
  (:export
   #:api-key
   #:*chat-request-function*
   #:*model*
   #:build-request
   #:chat
   #:make-message
   #:response-choices
   #:response-id
   #:response-message
   #:send-request))

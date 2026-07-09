;;;; package.lisp

(defpackage #:gwl-cl-harness
  (:use #:cl)
  (:local-nicknames (#:jzon #:com.inuoe.jzon)
                    (#:time #:local-time))
  (:export
   #:*api-key*
   #:*api-request-function*
   #:*context*
   #:*model*
   #:*slash-commands*
   #:build-request
   #:define-slash-command
   #:dispatch-slash-command
   #:help-slash-command
   #:lookup-slash-command
   #:make-message
   #:render-message
   #:repl
   #:response-choices
   #:response-id
   #:response-message
   #:send-messages
   #:send-prompt
   #:send-request))

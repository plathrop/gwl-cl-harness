;;;; gwl-cl-harness.lisp

;; TODOS:
;;
;; - Error handling throughout. Right now we're signaling errors
;;   everywhere which won't be a good experience for an end user.
;;
;; - Consider fetching API key with a function. Early on this can just
;;   re-read the environment every time, but later could plug in
;;   various back-ends for getting the key.
;;
;; - Separate display/rendering from the loop: particularly `chat`
;;   function.
;;
;;

(in-package #:gwl-cl-harness)

(defvar *api-key* (uiop:getenv "OPENROUTER_API_KEY")
  "API key used for requests to OpenRouter.")

(defparameter *api-url* "https://openrouter.ai/api/v1/chat/completions"
  "URL of the API endpoint.")

(defparameter *model* "moonshotai/kimi-k2.7-code"
  "Model ID for the model you want to use.")

;; Note: These are a minimum set, later we will need to add others for
;; completeness.
(defparameter +valid-message-roles+ '("assistant" "system" "user")
  "Allowed values for the role field in a chat message.")

(defun make-message (&key role content)
  "Creates a new message for the chat.

ROLE must be one of +VALID-MESSAGE-ROLES+ or a matching keyword.
CONTENT must be a string representing the message content.

Returns a hash table representing a MESSAGE."
  (check-type role (or keyword string))
  (check-type content string)
  (let ((message (make-hash-table :test #'equal))
        (role (string-downcase (string role))))
    (unless (member role +valid-message-roles+ :test #'string=)
      (error "Invalid role ~a, must be one of ~a" role +valid-message-roles+))
    (setf (gethash "role" message) role)
    (setf (gethash "content" message) content)
    message))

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

(defparameter *chat-request-function* 'send-request
  "The function used to send a chat request to the API.

Intended for use in testing.")

(defparameter *model* "moonshotai/kimi-k2.7-code"
  "Model ID for the model you want to use.")

;; Note: These are a minimum set, later we will need to add others for
;; completeness.
(defparameter +valid-message-roles+ '("assistant" "system" "user")
  "Allowed values for the role field in a chat message.")

(defun make-message (&key role content)
  "Creates a new message for the chat.

ROLE must be one of +VALID-MESSAGE-ROLES+ or a matching keyword.
CONTENT must be a string representing the message content."
  (check-type role (or keyword string))
  (check-type content string)
  (let ((message (make-hash-table :test #'equal))
        (role (string-downcase (string role))))
    (unless (member role +valid-message-roles+ :test #'string=)
      (error "Invalid role ~a, must be one of ~a" role +valid-message-roles+))
    (setf (gethash "role" message) role)
    (setf (gethash "content" message) content)
    message))

(defun build-request (messages)
  "Builds an API request from a sequence of MESSAGES."
  (check-type messages sequence)
  (let ((req (make-hash-table :test #'equal)))
    (setf (gethash "model" req) *model*)
    (setf (gethash "messages" req) messages)
    req))

(defun send-request (request)
  "Sends REQUEST to the API."
  (check-type request hash-table)
  (let* ((body (jzon:stringify request))
         (response (dex:post *api-url*
                             :content body
                             :headers `(("Content-Type" . "application/json")
                                        ("Authorization" . ,(format nil "Bearer ~A" *api-key*))))))
    (jzon:parse response)))

(defun response-id (response)
  "Extracts the response id of RESPONSE.

RESPONSE must be a hash table."
  (check-type response hash-table)
  (or (gethash "id" response)
      (error "Malformed API response has no key 'id'.")))

(defun response-choices (response)
  "Extracts the choices field of RESPONSE."
  (check-type response hash-table)
  (or (gethash "choices" response)
      (error "Malformed API response has no key 'choices'.")))

;; TODO: guard against empty choices.
(defun response-message (response)
  "Extracts the message from RESPONSE."
  (check-type response (or null hash-table))
  (when response
    (let* ((choices (response-choices response))
           (choice (aref choices 0)))
      (gethash "message" choice))))

;; TODO: This function is really a placeholder to make layer 0 work.
;; It should be adjusted later when we separate the API layer from the
;; UI/rendering layer.
(defun chat (prompt)
  "Sends PROMPT and returns the assistant response string."
  (check-type prompt string)
  (let* ((message (make-message :role "user" :content prompt))
         (messages (vector message))
         (request (build-request messages))
         (response (funcall *chat-request-function* request))
         (msg (response-message response))
         (content (gethash "content" msg))
         (role (gethash "role" msg)))
    (unless (and content role)
      (error "Malformed API response does not contain content and role."))
    (format nil "~a: ~a" role content)))

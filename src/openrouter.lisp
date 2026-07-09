(in-package :gwl-cl-harness)

(defparameter *api-request-function* 'send-request
  "Function used to send a request to the OpenRouter API.

Intended for use in testing.")

;;;;;;;;;;;;;;
;; Requests ;;
;;;;;;;;;;;;;;

(defun build-request (messages)
  "Builds an OpenRouter API request from a vector of MESSAGES."
  (check-type messages sequence)
  (let ((req (make-hash-table :test #'equal)))
    (setf (gethash "model" req) *model*)
    (setf (gethash "messages" req) messages)
    req))

(defun send-request (request)
  "Sends REQUEST to the OpenRouter API."
  (check-type request hash-table)
  (let* ((body (jzon:stringify request))
         (response (dex:post *api-url*
                             :content body
                             :headers `(("Content-Type" . "application/json")
                                        ("Authorization" . ,(format nil "Bearer ~A" *api-key*))))))
    (jzon:parse response)))

;;;;;;;;;;;;;;;
;; Responses ;;
;;;;;;;;;;;;;;;

;; TODO: We currently don't do anything with the `created` field of
;; the response (a unix timestamp). Can/should we use this as the
;; timestamp for message rendering?

(defun response-id (response)
  "Extracts the response id of RESPONSE.

RESPONSE must be a hash table representing an OpenRouter API response."
  (check-type response hash-table)
  (or (gethash "id" response)
      (error "Malformed API response has no key 'id'.")))

(defun response-choices (response)
  "Extracts the choices field of RESPONSE.

RESPONSE must be a hash table representing an OpenRouter API response."
  (check-type response hash-table)
  (or (gethash "choices" response)
      (error "Malformed API response has no key 'choices'.")))

;; TODO: guard against empty choices.
(defun response-message (response)
  "Extracts the message from RESPONSE.

RESPONSE must be null or a hash table representing an OpenRouter API
response. Returns nil if RESPONSE is null."
  (check-type response (or null hash-table))
  (when response
    (let* ((choices (response-choices response))
           (choice (aref choices 0)))
      (gethash "message" choice))))

;;;;;;;;;;;;;;;
;; Interface ;;
;;;;;;;;;;;;;;;

(defun send-prompt (prompt)
  "Sends a single  PROMPT and returns the assistant MESSAGE (a hash table).

The wire response envelope is private to this function."
  (check-type prompt string)
  (let* ((message (make-message :role "user" :content prompt))
         (messages (list message))
         (request (build-request messages))
         (response (funcall *api-request-function* request)))
    (response-message response)))

(defun send-messages (messages)
  "Send a list of MESSAGES all at once to the API.

This is how we build up a context for a full conversation."
  (check-type messages list)
  (let* ((request (build-request messages))
         (response (funcall *api-request-function* request)))
    (response-message response)))

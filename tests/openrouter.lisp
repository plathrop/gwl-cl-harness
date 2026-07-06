;;;; tests/openrouter.lisp

(in-package #:gwl-cl-harness/tests)

(defun make-openrouter-fake-response (content)
  "Build a fake OpenRouter chat response shaped like jzon would return:
   {\"choices\": [{\"message\": {\"role\": \"assistant\", \"content\": content}}]}"
  (let ((message-ht (make-hash-table :test 'equal))
        (choice-ht (make-hash-table :test 'equal))
        (response-ht (make-hash-table :test 'equal)))
    (setf (gethash "role" message-ht) "assistant"
          (gethash "content" message-ht) content)
    (setf (gethash "message" choice-ht) message-ht)
    (setf (gethash "choices" response-ht) (vector choice-ht))
    response-ht))

;;; response-message tests

(in-suite harness-suite)

(test response-message-returns-message-hash-table
  "response-message should return the message hash table from the first choice."
  (let ((msg (response-message (make-openrouter-fake-response "The answer is 42."))))
    (is (hash-table-p msg))
    (is (string= "assistant" (gethash "role" msg)))
    (is (string= "The answer is 42." (gethash "content" msg)))))

(test response-message-returns-nil-for-nil-response
  "response-message should return nil when passed nil."
  (is (null (response-message nil))))

(test response-message-errors-on-malformed-response
  "response-message should error when response has no choices key."
  (signals error
    (response-message (make-hash-table :test 'equal))))

;;; response-id tests

(test response-id-extracts-id
  "response-id should return the id string from a response."
  (let ((response (make-openrouter-fake-response "hi")))
    (setf (gethash "id" response) "gen-abc123")
    (is (string= "gen-abc123" (response-id response)))))

(test response-id-errors-on-missing-id
  "response-id should error when the response has no id key."
  (signals error
    (response-id (make-openrouter-fake-response "hi"))))

(test response-id-errors-on-non-hash-table
  "response-id should error when passed a non-hash-table."
  (signals type-error
    (response-id "not a hash table")))

;;; response-choices tests

(test response-choices-extracts-choices
  "response-choices should return the choices vector."
  (let* ((response (make-openrouter-fake-response "hi"))
         (choices (response-choices response)))
    (is (vectorp choices))
    (is (= 1 (length choices)))))

(test response-choices-errors-on-missing-choices
  "response-choices should error when choices key is absent."
  (signals error
    (response-choices (make-hash-table :test 'equal))))

;;; send-prompt tests

(test send-prompt-returns-assistant-message
  "send-prompt should compose a single user message, call
   *api-request-function*, and return the extracted assistant MESSAGE
   (not a formatted string). The wire response envelope is private to
   send-prompt."
  (let ((captured nil))
    (flet ((mock-request (body)
             (push body captured)
             (make-openrouter-fake-response "mocked content")))
      (let ((*api-request-function* #'mock-request))
        (let ((result (send-prompt "prompt one")))
          (is (hash-table-p result))
          (is (string= "assistant" (gethash "role" result)))
          (is (string= "mocked content" (gethash "content" result))))
        (is (= 1 (length captured))))
      (let ((req (first captured)))
        (is (string= *model* (gethash "model" req)))
        (let ((messages (gethash "messages" req)))
          (is (= 1 (length messages)))
          (let ((msg (elt messages 0)))
            (is (string= "user" (gethash "role" msg)))
            (is (string= "prompt one" (gethash "content" msg)))))))))

;;;; tests/main.lisp

(in-package #:gwl-cl-harness/tests)

(def-suite harness-suite
  :description "Unit tests for the gwl-cl-harness agent.")

(in-suite harness-suite)

(defun make-fake-response (content)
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

(test make-message-returns-hash-table
  "make-message should produce an equal hash table with string keys role and content."
  (let ((msg (make-message :role "user" :content "hello")))
    (is (hash-table-p msg))
    (is (string= "user" (gethash "role" msg)))
    (is (string= "hello" (gethash "content" msg)))))

(test make-message-accepts-string-role
  "make-message should accept a string for :role."
  (let ((msg (make-message :role "assistant" :content "hi")))
    (is (hash-table-p msg))
    (is (string= "assistant" (gethash "role" msg)))
    (is (string= "hi" (gethash "content" msg)))))

(test make-message-accepts-keyword-role
  "make-message should accept a keyword for :role."
  (let ((msg (make-message :role :assistant :content "hi")))
    (is (hash-table-p msg))
    (is (string= "assistant" (gethash "role" msg)))
    (is (string= "hi" (gethash "content" msg)))))

(test build-request-has-model-and-messages
  "build-request should produce a request body hash table for the API."
  (let* ((msg (make-message :role "user" :content "test"))
         (req (build-request (vector msg))))
    (is (hash-table-p req))
    (is (stringp (gethash "model" req)))
    (is (eq msg (elt (gethash "messages" req) 0)))))

(test response-message-returns-message-hash-table
  "response-message should return the message hash table from the first choice."
  (let ((msg (response-message (make-fake-response "The answer is 42."))))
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
  (let ((response (make-fake-response "hi")))
    (setf (gethash "id" response) "gen-abc123")
    (is (string= "gen-abc123" (response-id response)))))

(test response-id-errors-on-missing-id
  "response-id should error when the response has no id key."
  (signals error
    (response-id (make-fake-response "hi"))))

(test response-id-errors-on-non-hash-table
  "response-id should error when passed a non-hash-table."
  (signals type-error
    (response-id "not a hash table")))

;;; response-choices tests

(test response-choices-extracts-choices
  "response-choices should return the choices vector."
  (let* ((response (make-fake-response "hi"))
         (choices (response-choices response)))
    (is (vectorp choices))
    (is (= 1 (length choices)))))

(test response-choices-errors-on-missing-choices
  "response-choices should error when choices key is absent."
  (signals error
    (response-choices (make-hash-table :test 'equal))))

;;; make-message error tests

(test make-message-rejects-invalid-role
  "make-message should error on a role not in +valid-message-roles+."
  (signals error
    (make-message :role "overlord" :content "hi")))

(test make-message-rejects-non-string-content
  "make-message should error when content is not a string."
  (signals type-error
    (make-message :role "user" :content 42)))

(test chat-calls-request-function-and-returns-content
  "chat should compose a single user message, call *chat-request-function*,
   and return the extracted assistant content."
  (let ((captured nil))
    (flet ((mock-request (body)
             (push body captured)
             (make-fake-response "mocked content")))
      (let ((*chat-request-function* #'mock-request))
        (let ((result (chat "prompt one")))
          (is (stringp result))
          (is (string= "assistant: mocked content" result)))
        (is (= 1 (length captured))))
      (let ((req (first captured)))
        (is (string= *model* (gethash "model" req)))
        (let ((messages (gethash "messages" req)))
          (is (= 1 (length messages)))
          (let ((msg (elt messages 0)))
            (is (string= "user" (gethash "role" msg)))
            (is (string= "prompt one" (gethash "content" msg)))))))))

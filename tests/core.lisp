;;;; tests/core.lisp

(in-package #:gwl-cl-harness/tests)

(def-suite harness-suite
  :description "Unit tests for the gwl-cl-harness agent.")

(in-suite harness-suite)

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

;;; make-message error tests

(test make-message-rejects-invalid-role
  "make-message should error on a role not in +valid-message-roles+."
  (signals error
    (make-message :role "overlord" :content "hi")))

(test make-message-rejects-non-string-content
  "make-message should error when content is not a string."
  (signals type-error
    (make-message :role "user" :content 42)))

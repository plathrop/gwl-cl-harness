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
    (setf (gethash "choices" response-ht) (list choice-ht))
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

(test build-request-has-model-and-messages
  "build-request should produce a request body hash table for the API."
  (let* ((msg (make-message :role "user" :content "test"))
         (req (build-request (list msg))))
    (is (hash-table-p req))
    (is (stringp (gethash "model" req)))
    (is (equal (list msg) (gethash "messages" req)))))

(test extract-content-returns-assistant-content
  "extract-content should pull out the first assistant message content."
  (is (string= "The answer is 42."
               (extract-content (make-fake-response "The answer is 42.")))))

(test extract-content-returns-nil-on-empty-response
  "extract-content should return nil when no assistant content is present."
  (is (null (extract-content (make-hash-table :test 'equal)))))

(test chat-calls-request-function-and-returns-content
  "chat should compose a single user message, call *chat-request-function*,
   and return the extracted assistant content."
  (let ((captured nil))
    (flet ((mock-request (body)
             (push body captured)
             (make-fake-response "mocked content")))
      (let ((*chat-request-function* #'mock-request))
        (is (string= "mocked content" (chat "prompt one")))
        (is (= 1 (length captured))))
      (let ((req (first captured)))
        (is (string= *model* (gethash "model" req)))
        (let ((messages (gethash "messages" req)))
          (is (= 1 (length messages)))
          (let ((msg (first messages)))
            (is (string= "user" (gethash "role" msg)))
            (is (string= "prompt one" (gethash "content" msg)))))))))

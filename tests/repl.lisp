;;;; tests/repl.lisp

(in-package #:gwl-cl-harness/tests)

(in-suite harness-suite)

;;; render-message tests
;;;
;;; render-message takes (stream message &key author stamp).
;;; When stream is nil, format returns the rendered string.
;;; A fixed local-time:timestamp is used for deterministic output.

(defun make-test-message (role content)
  "Build a message hash table with ROLE and CONTENT for render tests."
  (let ((msg (make-hash-table :test 'equal)))
    (setf (gethash "role" msg) role
          (gethash "content" msg) content)
    msg))

(defparameter +test-stamp+
  (local-time:parse-timestring "2026-07-05T14:23:07")
  "Fixed UTC timestamp used in render-message tests.")

(test render-message-assistant-with-author-label
  "render-message should format a message with the given author label
   and a timestamp, followed by a newline."
  (let ((time:*default-timezone* time:+utc-zone+)
        (msg (make-test-message "assistant" "Hello there.")))
    (is (string= (format nil "agent [14:23:07] Hello there.~%")
                 (render-message nil msg :author "agent" :stamp +test-stamp+)))))

(test render-message-user-with-author-label
  "render-message should accept a user-role message and a user author
   label, producing the same format."
  (let ((time:*default-timezone* time:+utc-zone+)
        (msg (make-test-message "user" "Hi.")))
    (is (string= (format nil "user [14:23:07] Hi.~%")
                 (render-message nil msg :author "user" :stamp +test-stamp+)))))

(test render-message-falls-back-to-role-when-author-nil
  "render-message should use the message's role as the author label
   when :author is nil."
  (let ((time:*default-timezone* time:+utc-zone+)
        (msg (make-test-message "assistant" "No author given.")))
    (is (string= (format nil "assistant [14:23:07] No author given.~%")
                 (render-message nil msg :author nil :stamp +test-stamp+)))))

(test render-message-handles-multiline-content
  "render-message should preserve content including spaces."
  (let ((time:*default-timezone* time:+utc-zone+)
        (msg (make-test-message "assistant" "Line one. Line two.")))
    (is (string= (format nil "assistant [14:23:07] Line one. Line two.~%")
                 (render-message nil msg :author "assistant" :stamp +test-stamp+)))))

(test render-message-defaults-stamp-to-now
  "render-message should use (local-time:now) when :stamp is omitted."
  (let ((msg (make-test-message "assistant" "hello")))
    (let ((result (render-message nil msg)))
      ;; We can't predict the exact time, but we can check the shape.
      (is (search "assistant [" result))
      (is (search "] hello" result))
      ;; Should end with a newline.
      (is (char= #\Newline (char result (1- (length result))))))))

(test render-message-trims-leading-whitespace-from-content
  "render-message should left-trim leading spaces from content."
  (let ((time:*default-timezone* time:+utc-zone+)
        (msg (make-test-message "assistant" "  padded content")))
    (is (string= (format nil "assistant [14:23:07] padded content~%")
                 (render-message nil msg :author "assistant" :stamp +test-stamp+)))))

(test render-message-signals-type-error-on-non-hash-table
  "render-message should signal a type-error when message is not a
   hash-table."
  (signals type-error
    (render-message nil "not a hash-table")))

(test render-message-signals-type-error-on-invalid-author
  "render-message should signal a type-error when :author is not a
   string or nil."
  (let ((msg (make-test-message "assistant" "hi")))
    (signals type-error
      (render-message nil msg :author :keyword))))

(test render-message-signals-type-error-on-invalid-stamp
  "render-message should signal a type-error when :stamp is not a
   timestamp or nil."
  (let ((msg (make-test-message "assistant" "hi")))
    (signals type-error
      (render-message nil msg :stamp "not a timestamp"))))

;;; slash-command definition tests
;;;
;;; Test commands are defined at file top-level to keep individual
;;; tests clean (no setup/teardown per test).  Each uses a unique
;;; name to avoid collisions.

(define-slash-command ("/test-cmd" "Test help.") :ok)

(test define-slash-command-registers-function
  "define-slash-command should create a function and register it in
   *slash-commands*."
  (let ((fn (lookup-slash-command "/test-cmd")))
    (is (functionp fn))
    (is (eq :ok (funcall fn)))
    (is (string= "Test help." (help-slash-command "/test-cmd")))))

(test define-slash-command-redefinition-replaces
  "define-slash-command should replace an existing command on
   redefinition."
  (unwind-protect
       (progn
         (define-slash-command ("/test-cmd" "New help.") :new)
         (is (eq :new (funcall (lookup-slash-command "/test-cmd"))))
         (is (string= "New help." (help-slash-command "/test-cmd"))))
    ;; Restore the original for other tests.
    (define-slash-command ("/test-cmd" "Test help.") :ok)))

;;; lookup-slash-command tests

(test lookup-slash-command-finds-quit
  "lookup-slash-command should return the handler function for \"/quit\"."
  (let ((fn (lookup-slash-command "/quit")))
    (is (functionp fn))
    (is (eq :quit (funcall fn)))))

(test lookup-slash-command-returns-nil-for-unknown
  "lookup-slash-command should return nil for an unregistered command."
  (is (null (lookup-slash-command "/nope"))))

(test lookup-slash-command-finds-handler-by-exact-match
  "lookup-slash-command should require an exact command match, not a
   prefix."
  (is (null (lookup-slash-command "/qui"))))

(test lookup-slash-command-signals-type-error-on-non-string
  "lookup-slash-command should signal a type-error when passed a
   non-string argument."
  (signals type-error (lookup-slash-command nil))
  (signals type-error (lookup-slash-command :keyword)))

;;; help-slash-command tests

(test help-slash-command-returns-help-text-for-quit
  "help-slash-command should return the help string for \"/quit\"."
  (is (string= "Quits the REPL." (help-slash-command "/quit"))))

(test help-slash-command-returns-nil-for-unknown
  "help-slash-command should return nil for an unregistered command."
  (is (null (help-slash-command "/nope"))))

(test help-slash-command-signals-type-error-on-non-string
  "help-slash-command should signal a type-error when passed a
   non-string argument."
  (signals type-error (help-slash-command nil))
  (signals type-error (help-slash-command :keyword)))

;;; dispatch-slash-command tests

(test dispatch-slash-command-quit-returns-quit-keyword
  "dispatch-slash-command on \"/quit\" should return :quit so the loop
   knows to exit."
  (is (eq :quit (dispatch-slash-command "/quit"))))

(test dispatch-slash-command-unknown-signals-error
  "dispatch-slash-command should signal an error when the command is
   unknown."
  (signals error (dispatch-slash-command "/nope")))

(test dispatch-slash-command-unknown-error-message-names-command
  "dispatch-slash-command should include the command name in the error
   message."
  (handler-case (dispatch-slash-command "/nope")
    (error (c)
      (is (search "/nope" (princ-to-string c))))))

;;; Echo command: returns the &rest args list so dispatch-slash-command
;;; can verify that apply spreads arguments correctly.
(define-slash-command ("/echo" "Echoes args.")
  args)

(test dispatch-slash-command-passes-args-to-handler
  "dispatch-slash-command should spread args to the handler via apply."
  (is (equal '("hello" "world")
             (dispatch-slash-command "/echo" "hello" "world")))
  (is (equal '()
             (dispatch-slash-command "/echo"))))

(test dispatch-slash-command-quit-ignores-extra-args
  "dispatch-slash-command on \"/quit\" should ignore trailing args and
   still return :quit."
  (is (eq :quit (dispatch-slash-command "/quit" "extra" "args"))))

(test dispatch-slash-command-signals-type-error-on-non-string
  "dispatch-slash-command should signal a type-error when passed a
   non-string command-name."
  (signals type-error (dispatch-slash-command nil))
  (signals type-error (dispatch-slash-command :keyword)))

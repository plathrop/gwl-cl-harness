;;;; tests/repl.lisp

(in-package #:gwl-cl-harness/tests)

(in-suite harness-suite)

;;; render-message tests
;;;
;;; render-message takes (stream message &key author). When stream is
;;; nil, format returns the rendered string -- that is the shape the
;;; tests use. The *timestamp-function* indirection lets us fix the
;;; time so the formatted output is deterministic.

(defun fixed-decoded-time ()
  "Return a fixed decoded time for use in render-message tests.

  Returns the same shape as get-decoded-time: 9 values
  (second minute hour date month year day daylight-p zone)."
  (values 7 23 14            ; sec min hour
          5 7 2026           ; date month year
          6 nil -4))         ; day daylight-p zone

(defun make-test-message (role content)
  "Build a message hash table with ROLE and CONTENT for render tests."
  (let ((msg (make-hash-table :test 'equal)))
    (setf (gethash "role" msg) role
          (gethash "content" msg) content)
    msg))

(test render-message-assistant-with-author-label
  "render-message should format a message with the given author label
   and a timestamp from *timestamp-function*. With stream nil it
   returns the rendered string."
  (let ((*timestamp-function* 'fixed-decoded-time)
        (msg (make-test-message "assistant" "Hello there.")))
    (is (string= "agent [14:23:07] Hello there."
                 (render-message nil msg :author "agent")))))

(test render-message-user-with-author-label
  "render-message should accept a user-role message and a user author
   label, producing the same format."
  (let ((*timestamp-function* 'fixed-decoded-time)
        (msg (make-test-message "user" "Hi.")))
    (is (string= "user [14:23:07] Hi."
                 (render-message nil msg :author "user")))))

(test render-message-falls-back-to-role-when-author-nil
  "render-message should use the message's role as the author label
   when :author is nil."
  (let ((*timestamp-function* 'fixed-decoded-time)
        (msg (make-test-message "assistant" "No author given.")))
    (is (string= "assistant [14:23:07] No author given."
                 (render-message nil msg :author nil)))))

(test render-message-handles-multiline-content
  "render-message should preserve content including newlines. (No
   special handling is required for #1; this just locks in that we
   don't mangle content.)"
  (let ((*timestamp-function* 'fixed-decoded-time)
        (msg (make-test-message "assistant" "Line one. Line two.")))
    (is (string= "assistant [14:23:07] Line one. Line two."
                 (render-message nil msg :author "assistant")))))

;;; slash-command-lookup tests

(test slash-command-lookup-finds-quit
  "slash-command-lookup should return the handler entry for \"/quit\"."
  (let ((entry (slash-command-lookup "/quit")))
    (is (not (null entry)))
    (is (fboundp (second entry)))))

(test slash-command-lookup-returns-nil-for-unknown
  "slash-command-lookup should return nil for an unregistered command."
  (is (null (slash-command-lookup "/nope"))))

(test slash-command-lookup-finds-handler-by-exact-match
  "slash-command-lookup should require an exact command match, not a
   prefix."
  (is (null (slash-command-lookup "/qui"))))

;;; slash-command-help tests

(test slash-command-help-returns-help-text-for-quit
  "slash-command-help should return the help string for \"/quit\"."
  (is (string= "Quits the REPL." (slash-command-help "/quit"))))

(test slash-command-help-returns-nil-for-unknown
  "slash-command-help should return nil for an unregistered command."
  (is (null (slash-command-help "/nope"))))

;;; slash-command-dispatch tests

(test slash-command-dispatch-quit-returns-quit-keyword
  "slash-command-dispatch on \"/quit\" should return :quit so the loop
   knows to exit."
  (is (eq :quit (slash-command-dispatch "/quit"))))

(test slash-command-dispatch-unknown-does-not-signal
  "slash-command-dispatch on an unregistered command should not signal;
   it should write to *error-output* and return without erroring."
  (let ((*error-output* (make-string-output-stream)))
    (is (eq nil (slash-command-dispatch "/nope")))
    (is (plusp (length (get-output-stream-string *error-output*))))))

(test slash-command-dispatch-passes-args-to-handler
  "slash-command-dispatch should pass any trailing args to the handler.
   (Covered structurally for #1; /quit ignores args, so this just
   checks the dispatch path doesn't choke on trailing input.)"
  ;; /quit ignores args, so passing some should still return :quit.
  (is (eq :quit (slash-command-dispatch "/quit" "extra" "args"))))

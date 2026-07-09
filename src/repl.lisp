(in-package :gwl-cl-harness)

(defvar *slash-commands* ()
  "Alist mapping slash commands to their corresponding functions.")

(defvar *context* ()
  "Accumulated sequence of messages making up the full conversation context.")

(defmacro define-slash-command ((name help) &body body)
  (let* ((name-str (string-downcase name))
         (func-name (intern (format nil "SLASH-~A" (string-upcase (string-left-trim "/" name)))))
         (args-sym (intern "ARGS")))
    `(progn
       (defun ,func-name (&rest ,args-sym)
         (declare (ignorable ,args-sym))
         ,help
         ,@body)
       (setf *slash-commands*
             (remove ,name-str *slash-commands* :key #'car :test #'string=))
       (push (cons ,name-str (symbol-function ',func-name)) *slash-commands*)
       ',func-name)))

(define-slash-command ("/quit" "Quits the REPL.") :quit)

(defun lookup-slash-command (command-name)
  "Returns the function of the given slash COMMAND."
  (check-type command-name string)
  (cdr (assoc command-name *slash-commands* :test #'string=)))

(defun help-slash-command (command-name)
  "Returns the help text of the given slash COMMAND."
  (check-type command-name string)
  (documentation
   (cdr (assoc command-name *slash-commands* :test #'string=))
   'function))

(defun dispatch-slash-command (command-name &rest args)
  "Dispatches COMMAND to the appropriate function, passing ARGS."
  (check-type command-name string)
  (let ((command (lookup-slash-command command-name)))
    (unless command
      (error "No such command: `~a'" command-name))
    (apply #'funcall command args)))

(defun render-message (stream message &key author stamp)
  "Renders MESSAGE (a hash table) as a formatted string to STREAM.

STREAM is passed through to `format'.

If AUTHOR is a string, it will be used as the author in the rendering.
If AUTHOR is nil, the role from the message will be used instead."
  (check-type message hash-table)
  (check-type author (or null string))
  (check-type stamp (or null time:timestamp))
  (let ((author-label (or author (gethash "role" message)))
        (content (gethash "content" message))
        (timestamp (or stamp (time:now))))
    (format stream "~a [~a] ~a~%"
            author-label
            (time:format-timestring
             nil timestamp
             :format '((:hour 2) ":" (:min 2) ":" (:sec 2)))
            (string-left-trim '(#\Space) content))))

(defun repl (&key username agentname)
  "Starts a repl-style conversation with the agent.

If USERNAME is passed, it will be used as the name of the user in the
REPL prompt.

If AGENTNAME is passed, it will be used as the name of the agent when
printing responses."
  (let ((user (or username "user"))
        (agent (or agentname "agent"))
        input message response)
    (loop (format t "~a [~a]> " user
                  (time:format-timestring
                   nil (time:now)
                   :format '((:hour 2) ":" (:min 2) ":" (:sec 2))))
          (finish-output)
          (setf input (read-line))
          ;; TODO: Handle slash commands correctly
          (when (string= input "/quit")
            (return))
          (unless (uiop:emptyp input)
            (setf message (make-message :role :user :content input))
            (setf *context* (append *context* (list message)))
            (setf response (send-messages *context*))
            (setf *context* (append *context* (list response)))
            (render-message t response :author agent)))))

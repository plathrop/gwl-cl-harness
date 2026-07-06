(in-package :gwl-cl-harness)

(defparameter *timestamp-function* 'get-decoded-time
  "Function used to obtain the current time for message rendering.

Indirection intended for testing.")

(defparameter *slash-commands* '(("/quit" slash-quit "Quits the REPL."))
  "Alist mapping slash commands to their corresponding functions.")

(defun render-message (stream message &key author)
  "Renders MESSAGE (a hash table) as a formatted string to STREAM.

STREAM is passed through to `format'.

If AUTHOR is a string, it will be used as the author in the rendering.
If AUTHOR is nil, the role from the message will be used instead."
  (error "Not implemented"))

(defun slash-command-lookup (command)
  "Returns the function of the given slash COMMAND."
  (error "Not implemented"))

(defun slash-command-help (command)
  "Returns the help test of the given slash COMMAND."
  (error "Not implemented"))

(defun slash-command-dispatch (command &rest args)
  "Dispatches COMMAND to the appropriate function, passing ARGS."
  (error "Not implemented"))

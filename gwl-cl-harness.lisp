;;;; gwl-cl-harness.lisp

(in-package #:gwl-cl-harness)

(defvar *api-key* (uiop:getenv "OPENROUTER_API_KEY")
  "API key used for requests to OpenRouter.")

(defparameter *model* "moonshotai/kimi-k2.7-code"
  "Model ID for the model you want to use.")

(deftype message-role ()
  '(member :user :assistant :system))

(defun assert-message-role (value)
  (unless (typep value 'message-role)
    (error 'type-error :datum value :expected-type 'message-role))
  value)

(defclass message ()
  ((role
    :reader role
    :initarg :role
    :type message-role)
   (content
    :accessor content
    :initarg :content)))

(defmethod print-object ((msg message) stream)
  (print-unreadable-object (msg stream :type t)
    (with-accessors ((role role)
                     (content content))
        msg
      (format stream "~a: \"~a\"" (string-downcase (symbol-name role)) content))))

(defmethod initialize-instance :after ((msg message) &rest initargs)
  (declare (ignore initargs))
  (if (slot-boundp msg 'role)
      (assert-message-role (role msg))
      (error "A message must be initialized with a :role.")))

(defmethod (setf role) (new-role (msg message))
  (assert-message-role new-role)
  (setf (slot-value msg 'role) new-role))

(defmethod jzon:coerced-fields ((msg message))
  (list
   (list "role" (string-downcase (symbol-name (role msg))))
   (list "content" (content msg))))

(defun make-message (&key role content)
  "Safe constructor that sanitizes string or keyword inputs."
  (let ((sanitized-role
          (cond
            ((keywordp role) role)
            ((stringp role) (cond
                              ((string= role "user") :user)
                              ((string= role "assistant") :assistant)
                              ((string= role "system") :system)
                              (t :invalid-string)))
            (t role))))
    (make-instance 'message :role sanitized-role :content content)))

(defun message-list-p (lst)
  (and (listp lst)
       (every (lambda (m) (typep m 'message)) lst)))

(defclass openrouter-request ()
  ((model
    :accessor model
    :initform *model*)
   (messages
    :accessor messages
    :initarg :messages
    :initform nil
    :type (satisfies message-list-p))))

(defmethod print-object ((req openrouter-request) stream)
  (print-unreadable-object (req stream :type t)
    (with-accessors ((model model)
                     (messages messages))
        req
      (format stream "model: ~a, message count: ~D" model (length messages)))))

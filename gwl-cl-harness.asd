;;;; gwl-cl-harness.asd

(asdf:defsystem #:gwl-cl-harness
  :description "Toy LLM agent harness."
  :author "Grey Lathrop <grey@ember.st>"
  :license  "MIT - See LICENSE.md"
  :version "0.0.1"
  :serial t
  :depends-on (#:dexador
               #:com.inuoe.jzon)
  :components ((:file "package")
               (:file "gwl-cl-harness")))

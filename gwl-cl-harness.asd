;;;; gwl-cl-harness.asd

(asdf:defsystem
 #:gwl-cl-harness
 :description "Self-modifying LLM agent harness."
 :author "Grey Lathrop <grey@ember.st>"
 :license  "MIT - See LICENSE.md"
 :version "0.0.1"
 :serial t
 :depends-on (#:dexador
              #:com.inuoe.jzon
              #:local-time)
 :components ((:module "src"
                       :serial t
                       :components ((:file "package")
                                    (:file "gwl-cl-harness")
                                    (:file "openrouter")
                                    (:file "repl"))))
 :in-order-to ((test-op (test-op #:gwl-cl-harness/tests))))

(asdf:defsystem
 #:gwl-cl-harness/tests
 :description "Tests for gwl-cl-harness."
 :author "Grey Lathrop <grey@ember.st>"
 :license  "MIT - See LICENSE.md"
 :version "0.0.1"
 :serial t
 :depends-on (#:gwl-cl-harness
              #:fiveam)
 :components ((:module "tests"
                       :serial t
                       :components ((:file "package")
                                    (:file "core")
                                    (:file "openrouter")
                                    (:file "repl"))))
 :perform (test-op (op c)
                   (uiop:symbol-call :fiveam '#:run!
                                     (uiop:find-symbol* '#:harness-suite :gwl-cl-harness/tests))))

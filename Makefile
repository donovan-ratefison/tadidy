EMACS ?= /home/donovan/apps/emacs-canvas/bin/emacs
RARY ?= /home/donovan/dev/rary

# load-prefer-newer: an old rary.elc must not hide a newer rary.el.
.PHONY: test
test:
	$(EMACS) -Q --batch -L . -L $(RARY) --eval "(setq load-prefer-newer t)" \
	  -l test/tadidy-test.el -f ert-run-tests-batch-and-exit

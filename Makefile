EMACS ?= /home/donovan/apps/emacs-canvas/bin/emacs

.PHONY: test
test:
	$(EMACS) -Q --batch -L . -l test/tadidy-test.el -f ert-run-tests-batch-and-exit

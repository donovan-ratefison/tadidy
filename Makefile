EMACS ?= /home/donovan/apps/emacs-canvas/bin/emacs
RARY ?= /home/donovan/dev/rary
THEME ?= modus-operandi
ORG_FILES ?= ~/org/tasks.org ~/org/events.org ~/org/agenda.org

# A clean Emacs: no init file, maximized frame without bars, theme $(1).
clean-emacs = $(EMACS) -Q -mm -L . -L $(RARY) \
  --eval "(setq load-prefer-newer t inhibit-startup-screen t)" \
  --eval "(progn (tool-bar-mode -1) (menu-bar-mode -1) (scroll-bar-mode -1) (load-theme '$(1) t))"

# The film in a clean Emacs with the theme $(1).  "shots" uses the same command.
film = $(call clean-emacs,$(1)) -l tadidy-showcase --eval "(run-with-timer 1 nil 'tadidy-showcase)"

.PHONY: test showcase play shots compile

# load-prefer-newer: an old rary.elc must not hide a newer rary.el.
test:
	$(EMACS) -Q --batch -L . -L $(RARY) --eval "(setq load-prefer-newer t)" \
	  -l test/tadidy-test.el -l test/tadidy-motion-test.el -f ert-run-tests-batch-and-exit

# Compile on each run and delete the .elc files at the end: a stale
# .elc file never hides a newer .el file.
compile:
	$(MAKE) -C $(RARY) build
	$(EMACS) -Q --batch -L . -L $(RARY) --eval "(setq load-prefer-newer t)" \
	  -f batch-byte-compile tadidy-motion.el tadidy.el tadidy-showcase.el

# The film on the demo agenda (fictitious data).
showcase: compile
	$(call film,$(THEME)); rm -f tadidy-motion.elc tadidy.elc tadidy-showcase.elc

# Tadidy on your Org files, without the film.
# Écrit dans vos fichiers Org quand vous utilisez t.
play: compile
	$(call clean-emacs,$(THEME)) -l tadidy \
	  --eval "(setq org-agenda-files (mapcar 'expand-file-name '($(foreach f,$(ORG_FILES),\"$(f)\"))))" \
	  --eval "(run-with-timer 1 nil 'tadidy)"; rm -f tadidy-motion.elc tadidy.elc tadidy-showcase.elc

# The film on a private X server, with screenshots in out/.
shots: compile
	scripts/shots.sh out "" $(call film,modus-operandi) && \
	  scripts/shots.sh out -sombre $(call film,modus-vivendi); \
	  status=$$?; rm -f tadidy-motion.elc tadidy.elc tadidy-showcase.elc; exit $$status

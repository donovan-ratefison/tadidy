# Local settings (paths of this machine) go in config.mk, which git ignores.
-include config.mk
EMACS ?= emacs
RARY ?= ../rary
THEME ?= modus-operandi
ORG_FILES ?= $(HOME)/org/agenda.org

# rary is not compiled in $(RARY), and interpreted Lisp makes a lot of
# garbage at each frame.  The rules compile the files of rary that
# Tadidy loads in $(ELC), through links to the sources: nothing is
# written in $(RARY).  With load-prefer-newer, a newer source wins
# over an old .elc file.
ELC = out/elc
RARY_EL = rary-motion rary rary-fx rary-actions rary-image rary-group rary-panel rary-text rary-guide
ELC_FILES = tadidy-motion.elc tadidy.elc tadidy-showcase.elc tadidy-month.elc

# A clean Emacs: no init file, maximized frame without bars, theme $(1).
clean-emacs = $(EMACS) -Q -mm -L . -L $(ELC) -L $(RARY) \
  --eval "(setq load-prefer-newer t inhibit-startup-screen t)" \
  --eval "(progn (tool-bar-mode -1) (menu-bar-mode -1) (scroll-bar-mode -1) (load-theme '$(1) t))"

# The film in a clean Emacs with the theme $(1).  "shots" uses the same command.
# $(2) is the command of the film, tadidy-showcase by default.
film = $(call clean-emacs,$(1)) -l tadidy-showcase --eval "(run-with-timer 1 nil '$(or $(2),tadidy-showcase))"

.PHONY: test showcase showcase-hidden-room showcase-memory-palace showcase-world play shots \
  shots-hidden-room shots-memory-palace shots-world compile elc bench demo-video

# load-prefer-newer: an old rary.elc must not hide a newer rary.el.
test:
	$(EMACS) -Q --batch -L . -L $(RARY) --eval "(setq load-prefer-newer t)" \
	  -l test/tadidy-test.el -l test/tadidy-motion-test.el -l test/tadidy-month-test.el \
	  -l test/tadidy-life-test.el -l test/tadidy-add-test.el -l test/tadidy-juice-test.el \
	  -l test/tadidy-edit-test.el -l test/tadidy-glance-test.el -l test/tadidy-panel-test.el -l test/tadidy-sheet-test.el \
	  -l test/tadidy-rituals-test.el -l test/tadidy-rooms-test.el -l test/tadidy-rooms2-test.el \
	  -l test/tadidy-palace-objects-test.el -l test/tadidy-create-test.el -l test/tadidy-palace-decor-test.el \
	  -l test/tadidy-showcase-test.el -l test/tadidy-chords-test.el -l test/tadidy-lot-a-test.el \
	  -l test/tadidy-lot-b-test.el -l test/tadidy-lot-c-test.el -l test/tadidy-lot-d-test.el \
	  -l test/tadidy-lot-e-test.el -l test/tadidy-lot-f-test.el -l test/tadidy-palace-home-test.el \
	  -l test/tadidy-ambiance-test.el -l test/tadidy-world-test.el -l test/tadidy-clock-test.el \
	  -l test/tadidy-play-test.el -l test/tadidy-growth-test.el -l test/tadidy-create-panel-test.el \
	  -l test/tadidy-tiles-test.el -l test/tadidy-section-editor-test.el -l test/tadidy-preview-test.el \
	  -f ert-run-tests-batch-and-exit

# Compile on each run and delete the .elc files at the end: a stale
# .elc file never hides a newer .el file.
compile:
	$(MAKE) -C $(RARY) build
	$(MAKE) elc

# The Lisp files of rary and Tadidy, without the module of rary.
elc:
	mkdir -p $(ELC)
	for f in $(RARY_EL); do ln -sfr $(RARY)/$$f.el $(ELC)/$$f.el; done
	ln -sfnr $(RARY)/icons $(ELC)/icons
	$(EMACS) -Q --batch -L $(ELC) -L $(RARY) --eval "(setq load-prefer-newer t)" \
	  -f batch-byte-compile $(foreach f,$(RARY_EL),$(ELC)/$(f).el)
	$(EMACS) -Q --batch -L . -L $(ELC) -L $(RARY) --eval "(setq load-prefer-newer t)" \
	  -f batch-byte-compile tadidy-motion.el tadidy.el tadidy-showcase.el tadidy-month.el

# The film on the demo agenda (fictitious data).
showcase: compile
	$(call film,$(THEME)); rm -rf $(ELC_FILES) $(ELC)

# The film of the secret rooms on the demo agenda and the demo rooms.
showcase-hidden-room: compile
	$(call film,$(THEME),tadidy-showcase-rooms); rm -rf $(ELC_FILES) $(ELC)

# The film of the memory palace on the demo agenda and the demo rooms.
showcase-memory-palace: compile
	$(call film,$(THEME),tadidy-showcase-palace); rm -rf $(ELC_FILES) $(ELC)

# The film of the worlds on the demo agenda and the demo world article.org.
showcase-world: compile
	$(call film,$(THEME),tadidy-showcase-world); rm -rf $(ELC_FILES) $(ELC)

# Tadidy on your Org files, without the film.
# Écrit dans vos fichiers Org quand vous utilisez t.
play: compile
	$(call clean-emacs,$(THEME)) -l tadidy \
	  --eval "(setq org-agenda-files (mapcar 'expand-file-name '($(foreach f,$(ORG_FILES),\"$(f)\"))))" \
	  --eval "(run-with-timer 1 nil 'tadidy)"; rm -rf $(ELC_FILES) $(ELC)

# The film on a private X server, with screenshots in out/.
shots: compile
	scripts/shots.sh out "" $(call film,modus-operandi) && \
	  scripts/shots.sh out -sombre $(call film,modus-vivendi); \
	  status=$$?; rm -rf $(ELC_FILES) $(ELC); exit $$status

# The film of the secret rooms on a private X server, with a screenshot
# at each numbered step in out/salles/.
shots-hidden-room: compile
	SHOTS_FILES= scripts/shots.sh out/salles "" $(call film,modus-operandi,tadidy-showcase-rooms) && \
	  SHOTS_FILES= scripts/shots.sh out/salles -sombre $(call film,modus-vivendi,tadidy-showcase-rooms); \
	  status=$$?; rm -rf $(ELC_FILES) $(ELC); exit $$status

# The film of the memory palace on a private X server, with a
# screenshot at each numbered step in out/palais/.
shots-memory-palace: compile
	SHOTS_FILES= scripts/shots.sh out/palais "" $(call film,modus-operandi,tadidy-showcase-palace) && \
	  SHOTS_FILES= scripts/shots.sh out/palais -sombre $(call film,modus-vivendi,tadidy-showcase-palace); \
	  status=$$?; rm -rf $(ELC_FILES) $(ELC); exit $$status

# The film of the worlds on a private X server, with a screenshot at
# each numbered step in out/monde/.
WORLD_SHOTS = 01-route 02-heraut 03-monde-sombre 04-premier 05-lumiere 06-fil 07-construire \
  08-grandit 09-section 10-monde-accompli 11-jouer 12-tableau 13-parchemin 14-bulle \
  15-plein-ecran 16-fin 17-publier 18-chrono 19-sortie 20-quetes
shots-world: compile
	SHOTS_FILES="$(WORLD_SHOTS)" scripts/shots.sh out/monde "" $(call film,modus-operandi,tadidy-showcase-world) && \
	  SHOTS_FILES="$(WORLD_SHOTS)" scripts/shots.sh out/monde -sombre $(call film,modus-vivendi,tadidy-showcase-world); \
	  status=$$?; rm -rf $(ELC_FILES) $(ELC); exit $$status

# Frame times of the motion loop on a private X server, in out/bench.txt:
# a frame of 1920x1080 at the scale 1, then at the scale 2 (HiDPI).
# It uses the module of rary as it is: no cargo build.
bench: elc
	$(EMACS) -Q --batch -L . -L $(ELC) -L $(RARY) --eval "(setq load-prefer-newer t)" \
	  -f batch-byte-compile scripts/bench.el
	rm -f out/bench.txt out/bench-*-profile.txt
	scripts/bench.sh out/bench.txt echelle-1 1920x1080 1 $(call clean-emacs,modus-operandi) && \
	  scripts/bench.sh out/bench.txt hidpi 1920x1080 2 $(call clean-emacs,modus-operandi); \
	  status=$$?; rm -rf $(ELC_FILES) $(ELC) scripts/bench.elc; exit $$status

# The film recorded on a private X server with ffmpeg: docs/tadidy.mp4,
# docs/tadidy-poster.png, docs/tadidy.gif and docs/mois.png.  The raw
# capture stays in out/record.  It uses the module of rary as it is.
demo-video: elc
	scripts/record.sh docs out/record $(call film,modus-operandi); \
	  status=$$?; rm -rf $(ELC_FILES) $(ELC); exit $$status

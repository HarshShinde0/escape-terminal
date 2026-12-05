# Makefile - Escape Terminal
#
#   make          run the test suite
#   make run      play the game
#   make check    syntax check + test suite
#   make lint     run shellcheck (when installed)
#   make install  install under $(PREFIX), default ~/.local
#   make deb      build Debian/Ubuntu/Kali .deb package
#   make rpm      build Fedora/RHEL/openSUSE .rpm package
#   make tarball  build portable source tarball + SHA256SUMS
#   make apt-repo build multi-arch APT repository
#   make pages    build GitHub Pages bundle (APT repo + site + downloads)

PREFIX  ?= $(HOME)/.local
DESTDIR ?=

.PHONY: all run test test-online syntax check lint install uninstall \
        deb deb-all rpm tarball apt-repo rpm-repo pages clean

all: test

run:
	bash ./escape-terminal

test:
	bash tests/run-tests.sh

test-online:
	bash tests/test-online.sh

syntax:
	@for f in escape-terminal install.sh packaging/*.sh tests/*.sh \
		completions/escape-terminal.bash src/main.sh src/core/*.sh \
		src/rooms/room*/*.sh; do \
		bash -n "$$f" || exit 1; \
	done
	@echo "syntax OK"

check: syntax test test-online

lint:
	@if command -v shellcheck >/dev/null 2>&1; then \
		shellcheck -x -P SCRIPTDIR escape-terminal install.sh completions/escape-terminal.bash \
			packaging/*.sh tests/*.sh src/main.sh src/core/*.sh src/rooms/room*/*.sh; \
	else \
		echo "shellcheck not installed - skipping"; \
	fi

install:
	bash install.sh --prefix "$(PREFIX)" $(if $(DESTDIR),--destdir "$(DESTDIR)")

uninstall:
	bash install.sh --uninstall --prefix "$(PREFIX)" $(if $(DESTDIR),--destdir "$(DESTDIR)")

deb:
	bash packaging/build-deb.sh $(if $(ARCH),--arch "$(ARCH)")

deb-all:
	bash packaging/build-deb.sh --all-arches

rpm:
	bash packaging/build-rpm.sh

tarball:
	bash packaging/build-tarball.sh

apt-repo:
	bash packaging/build-apt-repo.sh $(if $(KEY),--key "$(KEY)")

rpm-repo:
	bash packaging/build-rpm-repo.sh $(if $(KEY),--key "$(KEY)")

pages:
	bash packaging/publish-gh-pages.sh $(if $(KEY),--key "$(KEY)") $(if $(REPO_URL),--url "$(REPO_URL)")

clean:
	rm -rf build

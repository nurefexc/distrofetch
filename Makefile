# SPDX-License-Identifier: MIT
# Copyright (c) 2026 nurefexc

PREFIX ?= /usr/local
BINDIR ?= $(PREFIX)/bin
LIBDIR ?= $(PREFIX)/lib/distrofetch
DOCDIR ?= $(PREFIX)/share/doc/distrofetch
LICENSEDIR ?= $(PREFIX)/share/licenses/distrofetch
SYSTEMD_USER_DIR ?= $(PREFIX)/lib/systemd/user
MANDIR ?= $(PREFIX)/share/man
BASHCOMPDIR ?= $(PREFIX)/share/bash-completion/completions
ZSHCOMPDIR ?= $(PREFIX)/share/zsh/site-functions

.PHONY: all test check install uninstall

all:
	@echo "distrofetch: nothing to build"
	@echo "Run 'make test' or 'make install PREFIX=/usr/local'"

test:
	./tests/smoke-test.sh

check:
	bash -n distrofetch lib/common.sh drivers/*.sh watchers/*.sh
	./distrofetch --config ./config.json check-config

install:
	install -d "$(DESTDIR)$(BINDIR)" "$(DESTDIR)$(LIBDIR)/drivers" "$(DESTDIR)$(LIBDIR)/lib" "$(DESTDIR)$(LIBDIR)/watchers" "$(DESTDIR)$(DOCDIR)" "$(DESTDIR)$(LICENSEDIR)"
	install -m 0755 distrofetch "$(DESTDIR)$(LIBDIR)/distrofetch"
	install -m 0644 lib/common.sh "$(DESTDIR)$(LIBDIR)/lib/common.sh"
	install -m 0755 drivers/*.sh "$(DESTDIR)$(LIBDIR)/drivers/"
	install -m 0755 watchers/*.sh "$(DESTDIR)$(LIBDIR)/watchers/"
	install -m 0644 config.json "$(DESTDIR)$(DOCDIR)/config.example.json"
	install -m 0644 README.md SPEC.md "$(DESTDIR)$(DOCDIR)/"
	install -m 0644 LICENSE "$(DESTDIR)$(LICENSEDIR)/LICENSE"
	install -d "$(DESTDIR)$(MANDIR)/man1" "$(DESTDIR)$(BASHCOMPDIR)" "$(DESTDIR)$(ZSHCOMPDIR)"
	install -m 0644 contrib/man/man1/distrofetch.1 "$(DESTDIR)$(MANDIR)/man1/distrofetch.1"
	install -m 0644 contrib/completions/distrofetch.bash "$(DESTDIR)$(BASHCOMPDIR)/distrofetch"
	install -m 0644 contrib/completions/_distrofetch "$(DESTDIR)$(ZSHCOMPDIR)/_distrofetch"
	ln -sfn "$(LIBDIR)/distrofetch" "$(DESTDIR)$(BINDIR)/distrofetch"

uninstall:
	rm -f "$(DESTDIR)$(BINDIR)/distrofetch"
	rm -rf "$(DESTDIR)$(LIBDIR)"
	rm -rf "$(DESTDIR)$(DOCDIR)"
	rm -rf "$(DESTDIR)$(LICENSEDIR)"
	rm -f "$(DESTDIR)$(MANDIR)/man1/distrofetch.1"
	rm -f "$(DESTDIR)$(BASHCOMPDIR)/distrofetch"
	rm -f "$(DESTDIR)$(ZSHCOMPDIR)/_distrofetch"

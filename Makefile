.PHONY: all install uninstall test lint format clean help

PREFIX ?= /usr/local
BINDIR ?= $(PREFIX)/bin
LIBDIR ?= $(PREFIX)/lib/themer
MANDIR ?= $(PREFIX)/share/man
DATADIR ?= $(PREFIX)/share/themer

VERSION := $(shell grep -m1 'THEMER_VERSION=' bin/themer | cut -d'"' -f2)

all: lint test

help:
	@echo "themer $(VERSION) - Makefile targets"
	@echo ""
	@echo "  make install     Install themer to $(PREFIX)"
	@echo "  make uninstall   Remove themer from $(PREFIX)"
	@echo "  make lint        Run shellcheck"
	@echo "  make test        Run tests"
	@echo "  make clean       Clean build artifacts"
	@echo ""
	@echo "Variables:"
	@echo "  PREFIX=$(PREFIX)"

install:
	@echo "Installing themer $(VERSION) to $(PREFIX)..."
	install -d $(DESTDIR)$(BINDIR)
	install -d $(DESTDIR)$(LIBDIR)
	install -d $(DESTDIR)$(MANDIR)/man1
	install -d $(DESTDIR)$(DATADIR)/themes
	install -m 755 bin/themer $(DESTDIR)$(BINDIR)/
	install -m 644 lib/*.sh $(DESTDIR)$(LIBDIR)/
	install -m 644 man/man1/themer.1 $(DESTDIR)$(MANDIR)/man1/
	install -m 644 share/themer/themes/* $(DESTDIR)$(DATADIR)/themes/
	@echo ""
	@echo "Installation complete!"
	@echo "Run 'themer --help' to get started."

uninstall:
	@echo "Uninstalling themer from $(PREFIX)..."
	rm -f $(DESTDIR)$(BINDIR)/themer
	rm -rf $(DESTDIR)$(LIBDIR)
	rm -f $(DESTDIR)$(MANDIR)/man1/themer.1
	rm -rf $(DESTDIR)$(DATADIR)
	@echo "Uninstallation complete."

lint:
	@echo "Running shellcheck..."
	shellcheck bin/themer lib/*.sh

test:
	@echo "Running tests..."
	@if command -v bats >/dev/null 2>&1; then \
		bats test/; \
	else \
		echo "bats not installed, skipping tests"; \
	fi

format:
	@echo "Formatting with shfmt..."
	shfmt -i 2 -w bin/themer lib/*.sh

clean:
	rm -rf build/
	find . -name "*.bak" -delete

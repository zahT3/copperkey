PREFIX ?= $(HOME)/.local

build/copperkey-auth: helper/auth.swift
	mkdir -p build
	xcrun swiftc -O -suppress-warnings -o $@ $<

.PHONY: install uninstall test lint demo
install:
	@if xcode-select -p >/dev/null 2>&1; then $(MAKE) build/copperkey-auth; else \
		echo "Skipped the Touch ID helper, which only --protect needs."; \
		echo "To add it: xcode-select --install, then make install"; fi
	mkdir -p "$(PREFIX)/bin"
	ln -sf "$(CURDIR)/copperkey" "$(PREFIX)/bin/copperkey"
	@case ":$$PATH:" in *":$(PREFIX)/bin:"*) echo "Ready. Copy a key and run: copperkey add";; \
		*) echo "Add this line to ~/.zshrc, then open a new terminal:"; \
		echo "  export PATH=\"$(PREFIX)/bin:\$$PATH\"";; esac

uninstall:
	rm -f "$(PREFIX)/bin/copperkey"

lint:
	python3 -m py_compile copperkey
	@if command -v shellcheck >/dev/null; then shellcheck -S warning tests/test.sh tests/homebrew.sh; fi

test: build/copperkey-auth
	bash tests/test.sh

demo:
	vhs docs/demo.tape

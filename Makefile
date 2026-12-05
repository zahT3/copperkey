PREFIX ?= $(HOME)/.local

build/copperkey-auth: helper/auth.swift
	mkdir -p build
	xcrun swiftc -O -suppress-warnings -o $@ $<

.PHONY: install uninstall test lint demo
install: build/copperkey-auth
	mkdir -p $(PREFIX)/bin
	ln -sf $(CURDIR)/copperkey $(PREFIX)/bin/copperkey

uninstall:
	rm -f $(PREFIX)/bin/copperkey

lint:
	python3 -m py_compile copperkey
	@if command -v shellcheck >/dev/null; then shellcheck -S warning tests/test.sh; fi

test: build/copperkey-auth
	bash tests/test.sh

demo:
	vhs docs/demo.tape

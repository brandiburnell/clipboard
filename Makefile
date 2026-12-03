APP := build/Clipboard.app
IDENTITY := Clipboard Dev

.PHONY: build bundle run clean

build:
	swift build -c release

bundle: build
	mkdir -p $(APP)/Contents/MacOS
	cp "$$(swift build -c release --show-bin-path)/Clipboard" $(APP)/Contents/MacOS/Clipboard
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	@if security find-certificate -c "$(IDENTITY)" >/dev/null 2>&1; then \
		codesign --force --sign "$(IDENTITY)" $(APP); \
	else \
		codesign --force --sign - $(APP); \
		echo "warning: no '$(IDENTITY)' certificate, signed ad-hoc. Ad-hoc signatures change every build, so macOS will re-ask for Accessibility each time. See README: Code-signing certificate."; \
	fi

run: bundle
	pkill -x Clipboard || true
	open $(APP)

clean:
	rm -rf .build build

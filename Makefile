APP := build/Clipboard.app
IDENTITY := Clipboard Dev
ARCHS := arm64 x86_64
BIN = $$(swift build -c release --show-bin-path)/Clipboard

.PHONY: build bundle app universal zip run clean

build:
	swift build -c release

bundle: build app

app:
	mkdir -p $(APP)/Contents/MacOS
	cp "$(BIN)" $(APP)/Contents/MacOS/Clipboard
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	@if [ -n "$(VERSION)" ]; then plutil -replace CFBundleShortVersionString -string "$(VERSION)" $(APP)/Contents/Info.plist; fi
	@if security find-certificate -c "$(IDENTITY)" >/dev/null 2>&1; then \
		codesign --force --sign "$(IDENTITY)" $(APP); \
	else \
		codesign --force --sign - $(APP); \
		echo "warning: no '$(IDENTITY)' certificate, signed ad-hoc. Ad-hoc signatures change every build, so macOS will re-ask for Accessibility each time. See README: Code-signing certificate."; \
	fi

# `--arch` for both needs full Xcode, so build each triple and join them.
universal:
	$(foreach a,$(ARCHS),swift build -c release --triple $(a)-apple-macosx14.0 &&) true
	mkdir -p build
	lipo -create -output build/Clipboard-universal $(foreach a,$(ARCHS),.build/$(a)-apple-macosx/release/Clipboard)

zip: universal
	$(MAKE) app BIN=build/Clipboard-universal
	rm -f build/Clipboard.zip
	ditto -c -k --keepParent $(APP) build/Clipboard.zip

run: bundle
	pkill -x Clipboard || true
	@# open fails with -600 if the old instance hasn't finished quitting yet.
	@while pgrep -x Clipboard >/dev/null; do sleep 0.1; done
	open $(APP)

clean:
	rm -rf .build build

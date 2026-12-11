APP := build/Clipboard.app
IDENTITY := Clipboard Dev
ARCHS := arm64 x86_64
BIN = $$(swift build -c release --show-bin-path)/Clipboard

.PHONY: build bundle app universal zip run install quit clean

build:
	swift build -c release

bundle: build app

app:
	mkdir -p $(APP)/Contents/MacOS
	cp "$(BIN)" $(APP)/Contents/MacOS/Clipboard
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	@if [ -f Resources/AppIcon.png ]; then mkdir -p $(APP)/Contents/Resources && scripts/make-icon.sh Resources/AppIcon.png $(APP)/Contents/Resources/AppIcon.icns; fi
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

run: bundle quit
	open $(APP)

install: bundle quit
	rm -rf /Applications/Clipboard.app
	cp -R $(APP) /Applications/
	@# An ad-hoc build has a new signature, which leaves the old Accessibility grant stale.
	@if codesign -dv /Applications/Clipboard.app 2>&1 | grep -q Signature=adhoc; then tccutil reset Accessibility dev.brandi.clipboard >/dev/null; fi
	open /Applications/Clipboard.app

quit:
	pkill -x Clipboard || true
	@# open fails with -600 if the old instance hasn't finished quitting yet.
	@while pgrep -x Clipboard >/dev/null; do sleep 0.1; done

clean:
	rm -rf .build build

APP := build/Pastey.app
IDENTITY := Pastey Dev
BIN = $$(swift build -c release --show-bin-path)/Pastey

.PHONY: build bundle app run install quit clean

build:
	swift build -c release

bundle: build app

app:
	mkdir -p $(APP)/Contents/MacOS
	cp "$(BIN)" $(APP)/Contents/MacOS/Pastey
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	@if [ -f Resources/AppIcon.png ]; then mkdir -p $(APP)/Contents/Resources && scripts/make-icon.sh Resources/AppIcon.png $(APP)/Contents/Resources/AppIcon.icns; fi
	@if security find-certificate -c "$(IDENTITY)" >/dev/null 2>&1; then \
		codesign --force --sign "$(IDENTITY)" $(APP); \
	else \
		codesign --force --sign - $(APP); \
		echo "warning: no '$(IDENTITY)' certificate, signed ad-hoc. Ad-hoc signatures change every build, so macOS will re-ask for Accessibility each time. See README: Code-signing certificate."; \
	fi

run: bundle quit
	open $(APP)

install: bundle quit
	@# Remove the copy from before the rename, but only if it is ours.
	@if [ "$$(defaults read /Applications/Clipboard.app/Contents/Info CFBundleIdentifier 2>/dev/null)" = dev.brandi.clipboard ]; then \
		pkill -x Clipboard || true; rm -rf /Applications/Clipboard.app; fi
	rm -rf /Applications/Pastey.app
	cp -R $(APP) /Applications/
	@# An ad-hoc build has a new signature, which leaves the old Accessibility grant stale.
	@# tccutil errors when macOS has never seen the app (first install); nothing to reset then.
	@if codesign -dv /Applications/Pastey.app 2>&1 | grep -q Signature=adhoc; then tccutil reset Accessibility dev.brandi.pastey >/dev/null 2>&1 || true; fi
	open /Applications/Pastey.app

quit:
	pkill -x Pastey || true
	@# open fails with -600 if the old instance hasn't finished quitting yet.
	@while pgrep -x Pastey >/dev/null; do sleep 0.1; done

clean:
	rm -rf .build build

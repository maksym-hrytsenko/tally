# Tally. Needs ../pocket-kit next to this repository (and xcodegen for the standalone app).
#   make test      unit tests on the iOS Simulator
#   make app       build and run the standalone app (with widgets) in the simulator
#   make device    build and install the standalone app on a connected iPhone
#   make strings   regenerate Localizable.strings from tools/strings.py
#   make icon      render the icon and logo from branding/*.svg
SIM ?= iPhone 17
STANDALONE = Standalone/TallyStandalone.xcodeproj
DERIVED = .build/standalone
APP = $(DERIVED)/Build/Products/Debug-iphonesimulator/TallyApp.app
.PHONY: test app device project strings icon

test:
	xcodebuild test -scheme tally-Package -destination 'platform=iOS Simulator,name=$(SIM)' -derivedDataPath .build/xcode -quiet
	python3 -m py_compile tools/strings.py

project:
	cd Standalone && xcodegen generate --quiet

app: project
	xcodebuild -project $(STANDALONE) -scheme TallyApp -destination 'platform=iOS Simulator,name=$(SIM)' -derivedDataPath $(DERIVED) -quiet build
	xcrun simctl boot "$(SIM)" 2>/dev/null || true
	open -a Simulator
	xcrun simctl install "$(SIM)" $(APP)
	xcrun simctl launch "$(SIM)" $$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' $(APP)/Info.plist) $(ARGS)

# Free Apple ID: the standalone app takes one of the 3 personal app slots; inside Pocket it takes none.
device: project
	@UDID=$$(xcrun devicectl list devices --hide-default-columns --columns udid --hide-headers 2>/dev/null | head -1 | tr -d ' '); \
	test -n "$$UDID" || (echo "No iPhone connected" && exit 1); \
	xcodebuild -project $(STANDALONE) -scheme TallyApp -destination "platform=iOS,id=$$UDID" -derivedDataPath $(DERIVED) -allowProvisioningUpdates -quiet build && \
	xcrun devicectl device install app --device $$UDID $(DERIVED)/Build/Products/Debug-iphoneos/TallyApp.app

strings:
	python3 tools/strings.py

icon:
	rsvg-convert -w 1024 -h 1024 branding/icon.svg -o branding/icon-1024.png
	rsvg-convert -w 1400 branding/logo.svg -o branding/logo.png
	cp branding/icon-1024.png Sources/Tally/Resources/Media.xcassets/TallyIcon.imageset/TallyIcon.png
	cp branding/icon-1024.png Standalone/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png

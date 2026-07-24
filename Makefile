APP_NAME := SoundOrder
EXECUTABLE := SoundOrderApp
BUNDLE := build/$(APP_NAME).app
INSTALL_DIR := $(HOME)/Applications
INSTALLED_BUNDLE := $(INSTALL_DIR)/$(APP_NAME).app
LEGACY_BUNDLE := $(INSTALL_DIR)/IO Prioritizer.app

.PHONY: build bundle diagnose icon install lint run test

build:
	swift build

bundle:
	swift build -c release
	rm -rf "$(BUNDLE)"
	mkdir -p "$(BUNDLE)/Contents/MacOS" "$(BUNDLE)/Contents/Resources"
	cp ".build/release/$(EXECUTABLE)" "$(BUNDLE)/Contents/MacOS/$(EXECUTABLE)"
	cp "Resources/Info.plist" "$(BUNDLE)/Contents/Info.plist"
	cp "Resources/SoundOrder.icns" "$(BUNDLE)/Contents/Resources/SoundOrder.icns"
	codesign --force --deep --sign - "$(BUNDLE)"

diagnose:
	swift run soundorder-diagnose

icon:
	./Scripts/generate-icon.sh

install: bundle
	mkdir -p "$(INSTALL_DIR)"
	-@osascript -e 'tell application id "com.hilli.IOPrioritizer" to quit' >/dev/null 2>&1
	rm -rf "$(LEGACY_BUNDLE)" "$(INSTALLED_BUNDLE)"
	ditto "$(BUNDLE)" "$(INSTALLED_BUNDLE)"
	open "$(INSTALLED_BUNDLE)"

lint:
	swift format lint --recursive --strict Package.swift Sources Tests

run: bundle
	open "$(BUNDLE)"

test:
	swift test

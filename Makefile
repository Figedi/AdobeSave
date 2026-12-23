.DEFAULT_GOAL := build
APP := build/AdobeSave.app
LOCAL_APP := $(HOME)/Applications/$(notdir $(APP))
-include .signing.local.mk
SIGNING_IDENTITY ?= -
SWIFT := swiftc -swift-version 5 -target $(shell uname -m)-apple-macosx13.0 -module-cache-path build/cache

SPARKLE := build/vendor/Sparkle
VERSION := $(shell plutil -extract CFBundleShortVersionString raw Info.plist)
RELEASE := build/releases/$(VERSION)
DMG := $(RELEASE)/AdobeSave-$(VERSION).dmg

.PHONY: build distribution run test clean dmg release publish
$(SPARKLE)/.ready: scripts/sparkle.sh
	bash scripts/sparkle.sh

distribution dmg: APP := build/distribution/AdobeSave.app
build distribution: $(SPARKLE)/.ready
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources build/cache
	ditto $(SPARKLE)/Sparkle.framework $(APP)/Contents/Frameworks/Sparkle.framework
	cp $(SPARKLE)/LICENSE $(APP)/Contents/Resources/Sparkle-LICENSE.txt
	cp Info.plist $(APP)/Contents/
	cp Resources/AdobeSave.icns $(APP)/Contents/Resources/
	plutil -lint $(APP)/Contents/Info.plist
	$(SWIFT) $(if $(filter build,$@),-D DEVELOPMENT) -O -F $(SPARKLE) -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks Sources/*.swift -o $(APP)/Contents/MacOS/AdobeSave
	codesign --force --sign "$(SIGNING_IDENTITY)" $(APP)
	codesign --verify --strict $(APP)
	touch $(APP)
	mkdir -p "$(HOME)/Applications"
	@if [ -L "$(LOCAL_APP)" ]; then \
		ln -sfn "$(CURDIR)/$(APP)" "$(LOCAL_APP)"; \
	else \
		ln -s "$(CURDIR)/$(APP)" "$(HOME)/Applications/"; \
	fi

run: build
	open $(APP)

test:
	mkdir -p build/cache
	$(SWIFT) Sources/Reminder.swift Sources/AdobeMonitor.swift Sources/Automation.swift Sources/Motion.swift Tests/main.swift -o build/tests
	build/tests

clean:
	@if [ -d build ]; then \
		find build -mindepth 1 -maxdepth 1 ! -name AdobeSave.app ! -name distribution -exec rm -rf {} +; \
	fi

dmg: distribution
	bash scripts/dmg.sh "$(APP)" "$(DMG)"
	codesign --force --sign "$(SIGNING_IDENTITY)" "$(DMG)"
	codesign --verify --strict "$(DMG)"

release: test dmg
	bash scripts/release.sh prepare

publish: $(SPARKLE)/.ready
	bash scripts/release.sh publish

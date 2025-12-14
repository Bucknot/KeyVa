.PHONY: generate build run test clean open help

help: ## Show this help message
	@echo 'Usage: make [target]'
	@echo ''
	@echo 'Available targets:'
	@awk 'BEGIN {FS = ":.*?## "} /^[a-zA-Z_-]+:.*?## / {printf "  %-15s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

generate: ## Generate Xcode project using XcodeGen
	@echo "🔧 Generating Xcode project..."
	xcodegen

build: generate ## Build the application
	@echo "🔨 Building KeyVa..."
	xcodebuild -scheme KeyVa -configuration Debug build

run: generate ## Build and run the application
	@echo "▶️  Building and running KeyVa..."
	xcodebuild -scheme KeyVa -configuration Debug build
	@echo "🚀 Launching KeyVa..."
	@open ~/Library/Developer/Xcode/DerivedData/KeyVa-*/Build/Products/Debug/KeyVa.app

test: generate ## Run all tests
	@echo "🧪 Running tests..."
	xcodebuild test -scheme KeyVa -destination 'platform=macOS' | xcpretty || xcodebuild test -scheme KeyVa -destination 'platform=macOS'

clean: ## Clean build artifacts
	@echo "🧹 Cleaning..."
	xcodebuild clean -scheme KeyVa
	rm -rf build/
	rm -rf ~/Library/Developer/Xcode/DerivedData/KeyVa-*
	rm -rf *.xcodeproj
	rm -rf *.xcworkspace

open: generate ## Open project in Xcode
	@echo "📂 Opening Xcode..."
	open KeyVa.xcodeproj

install-deps: ## Install development dependencies
	@echo "📦 Installing dependencies..."
	@if ! command -v xcodegen &> /dev/null; then \
		echo "Installing XcodeGen..."; \
		brew install xcodegen; \
	else \
		echo "✅ XcodeGen already installed"; \
	fi
	@if ! command -v xcpretty &> /dev/null; then \
		echo "Installing xcpretty (optional, for better test output)..."; \
		gem install xcpretty; \
	else \
		echo "✅ xcpretty already installed"; \
	fi

archive: generate ## Create release archive
	@echo "📦 Creating release archive..."
	xcodebuild -scheme Keyva -configuration Release archive -archivePath build/Keyva.xcarchive

export: archive ## Export app for distribution
	@echo "📤 Exporting app..."
	xcodebuild -exportArchive -archivePath build/Keyva.xcarchive -exportPath build/Release -exportOptionsPlist ExportOptions.plist

.DEFAULT_GOAL := help


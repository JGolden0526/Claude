# ChronoApp - iOS Calendar, Tasks & Reminders App
# Requires: Xcode 15+, XcodeGen

.PHONY: setup generate open clean

# Install XcodeGen and generate Xcode project
setup:
	@echo "Installing XcodeGen..."
	@brew install xcodegen || echo "XcodeGen already installed"
	@$(MAKE) generate

# Generate .xcodeproj from project.yml
generate:
	@echo "Generating Xcode project..."
	@xcodegen generate
	@echo "Project generated: ChronoApp.xcodeproj"

# Open in Xcode
open:
	@open ChronoApp.xcodeproj

# Full setup and open
launch: setup open

# Build for simulator (requires xcodebuild)
build:
	@xcodebuild -project ChronoApp.xcodeproj \
		-scheme ChronoApp \
		-destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
		-configuration Debug \
		build

# Run tests
test:
	@xcodebuild test \
		-project ChronoApp.xcodeproj \
		-scheme ChronoApp \
		-destination 'platform=iOS Simulator,name=iPhone 15 Pro'

# Clean build artifacts
clean:
	@rm -rf build/
	@xcodebuild clean -project ChronoApp.xcodeproj -scheme ChronoApp 2>/dev/null || true

# Remove generated project (keep sources)
reset:
	@rm -rf ChronoApp.xcodeproj

help:
	@echo "ChronoApp Build Commands:"
	@echo "  make setup    - Install XcodeGen + generate project"
	@echo "  make generate - Regenerate project from project.yml"
	@echo "  make open     - Open project in Xcode"
	@echo "  make build    - Build for iPhone 15 Pro simulator"
	@echo "  make test     - Run tests"
	@echo "  make clean    - Clean build artifacts"

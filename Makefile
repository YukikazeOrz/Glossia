.PHONY: generate open test clean

generate:
	xcodegen generate

open: generate
	open Glossia.xcodeproj

test: generate
	xcodebuild test \
		-project Glossia.xcodeproj \
		-scheme Glossia \
		-sdk iphonesimulator \
		-destination 'platform=iOS Simulator,name=iPhone 16' \
		CODE_SIGNING_ALLOWED=NO

clean:
	rm -rf Glossia.xcodeproj DerivedData build xcodebuild.log

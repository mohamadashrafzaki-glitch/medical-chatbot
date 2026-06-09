# Infrastructure — Open Items

- [x] Fix ios-build.yml plist step: strip whitespace before base64 --decode (macOS BSD strict) + empty-file guard. Root cause: corrupt/wrapped secret — re-uploaded clean.
- [x] Fix ios-build.yml: pin macos-15 (Xcode 16, pods need Swift 6) + archive via xcodebuild directly with CODE_SIGNING_ALLOWED=NO to bypass Flutter's Dev-Team gate. (macos-14/Xcode15 too old: Swift 6 syntax errors.)

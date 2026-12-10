# Taste

## Workflow

- After any code edits, re-run `flutter analyze` (must be clean) and the full `flutter test` suite; treat both passing as the definition of done. Confidence: 0.75
- Verifies Flutter changes on the connected Android device and inspects UI by `adb shell uiautomator dump` + pull, reading the XML text rather than screenshots. Confidence: 0.6
- For mobile-app UI/UX work, use the design skill's mobile-app path explicitly (corrected the assistant to "USE DESIGN MOBILE APP SKILL") rather than a generic design pass. Confidence: 0.55

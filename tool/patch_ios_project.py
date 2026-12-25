"""Make the generated Xcode project load env.json on every build.

ios/ is generated and not committed, so this re-applies the one-line change.
Safe to run more than once.
"""
import pathlib
import sys

project = pathlib.Path(__file__).resolve().parent.parent / "ios/Runner.xcodeproj/project.pbxproj"
STOCK = r'''shellScript = "/bin/sh \"$FLUTTER_ROOT/packages/flutter_tools/bin/xcode_backend.sh\" build";'''
PATCHED = STOCK.replace(
    'shellScript = "', r'''shellScript = "if [ -f \"$SRCROOT/../tool/ios_env_defines.sh\" ]; then . \"$SRCROOT/../tool/ios_env_defines.sh\"; fi\n''')

text = project.read_text()
if PATCHED in text:
    print("iOS project already loads env.json")
elif text.count(STOCK) == 1:
    project.write_text(text.replace(STOCK, PATCHED))
    print("iOS project now loads env.json on every build")
else:
    sys.exit("Could not find Flutter's build step in the Xcode project; nothing changed.")

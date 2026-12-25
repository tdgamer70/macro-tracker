# Sourced by the iOS "Run Script" build phase. Adds every setting in env.json to
# Flutter's compile-time defines, so any build has them: `flutter run`,
# `flutter build`, or Xcode's Run button. A value passed with --dart-define or
# --dart-define-from-file still wins.
_env_json="${SRCROOT:-ios}/../env.json"
if [ -f "$_env_json" ]; then
  if _defines=$(python3 -I - "$_env_json" "${DART_DEFINES:-}" <<'PY'
import base64, json, sys

settings = json.load(open(sys.argv[1]))
defines = [d for d in sys.argv[2].split(",") if d]
given = {base64.b64decode(d).decode().split("=", 1)[0] for d in defines}
for key, value in settings.items():
    if key not in given:
        defines.append(base64.b64encode(f"{key}={value}".encode()).decode())
print(",".join(defines))
PY
  ); then
    export DART_DEFINES="$_defines"
  else
    echo "warning: could not read env.json; building without its settings"
  fi
else
  echo "warning: no env.json; photo logging will not work in this build"
fi

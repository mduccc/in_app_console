#!/usr/bin/env bash

# Script to check that version bumps match the changes since the versions
# published on pub.dev.
#
# Checks:
#   Every package   : bumped if lib/ differs from the published version
#   in_app_console  : major bump if a published extension no longer compiles
#                     against the local in_app_console
#   Each extension  : major bump if it requires a new in_app_console major
#
# Not checked: other public API or behavior changes. Compare lib/ with the
# published sources (path printed at the end) to choose major, minor or patch.
#
# Requires network access.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(dirname "$SCRIPT_DIR")"
TMP_ROOT="${TMPDIR:-/tmp}"
WORK_DIR="$(mktemp -d "${TMP_ROOT%/}/iac_published.XXXXXX")" || exit 1
MAX_JOBS=4

PASS=0
FAIL=0

GREEN='\033[0;32m'
RED='\033[0;31m'
BOLD='\033[1m'
RESET='\033[0m'

ok()   { echo -e "  ${GREEN}✅  $1${RESET}"; PASS=$((PASS + 1)); }
fail() { echo -e "  ${RED}❌  $1${RESET}"; FAIL=$((FAIL + 1)); }

pubspec_version() { grep -E '^version:' "$1/pubspec.yaml" | sed -E 's/version:[[:space:]]*//'; }
core_major() { grep -oE 'in_app_console: \^[0-9]+' "$1/pubspec.yaml" | grep -oE '[0-9]+$'; }
local_dir() { [ "$1" = in_app_console ] && echo "$ROOT_DIR" || echo "$ROOT_DIR/packages/$1"; }

# Prints major, minor, patch, none or lower for the change from $1 to $2.
bump_level() {
  local a b c x y z
  IFS=. read -r a b c <<< "${1%%[-+]*}"
  IFS=. read -r x y z <<< "${2%%[-+]*}"
  if   [ "$x" -ne "$a" ]; then [ "$x" -gt "$a" ] && echo major || echo lower
  elif [ "$y" -ne "$b" ]; then [ "$y" -gt "$b" ] && echo minor || echo lower
  elif [ "$z" -ne "$c" ]; then [ "$z" -gt "$c" ] && echo patch || echo lower
  else echo none
  fi
}

# Downloads the latest published version of package $1.
# Leaves $1.status: published, unpublished or error.
download() {
  local name=$1 json="$WORK_DIR/$1.json" code version
  code=$(curl -sL -m 30 -o "$json" -w '%{http_code}' "https://pub.dev/api/packages/$name")
  if [ "$code" = 404 ]; then echo unpublished > "$WORK_DIR/$name.status"; return; fi
  echo error > "$WORK_DIR/$name.status"
  [ "$code" = 200 ] || return
  version=$(grep -oE '"latest":\{"version":"[^"]+"' "$json" | sed -E 's/.*"([^"]+)"$/\1/')
  [ -n "$version" ] || return
  mkdir -p "$WORK_DIR/$name"
  curl -sfL -m 60 -o "$WORK_DIR/$name.tar.gz" "https://pub.dev/api/archives/$name-$version.tar.gz" &&
    tar xzf "$WORK_DIR/$name.tar.gz" -C "$WORK_DIR/$name" &&
    echo published > "$WORK_DIR/$name.status"
}

# Analyzes published extension $1 against the local in_app_console.
# Leaves $1.compat: ok, broken or error.
check_compat() {
  local name=$1 dir="$WORK_DIR/compat/$1"
  mkdir -p "$dir" && cp -R "$WORK_DIR/$name/." "$dir/" && cd "$dir" || return
  printf 'dependency_overrides:\n  in_app_console:\n    path: "%s"\n' "$ROOT_DIR" > pubspec_overrides.yaml
  echo error > "$WORK_DIR/$name.compat"
  flutter pub get > "$WORK_DIR/$name.log" 2>&1 || return
  dart analyze --no-fatal-warnings lib > "$WORK_DIR/$name.log" 2>&1
  case $? in
    0) echo ok > "$WORK_DIR/$name.compat" ;;
    3) echo broken > "$WORK_DIR/$name.compat" ;;
  esac
}

export -f download check_compat
export WORK_DIR ROOT_DIR

echo ""
echo -e "${BOLD}========================================"
echo -e " Breaking Change Check (against pub.dev)"
echo -e "========================================${RESET}"

EXTENSIONS=$(for d in "$ROOT_DIR"/packages/*/; do basename "$d"; done)

printf '%s\n' in_app_console $EXTENSIONS | xargs -P "$MAX_JOBS" -I{} bash -c 'download {}'

PUBLISHED_EXTENSIONS=$(for e in $EXTENSIONS; do
  [ "$(cat "$WORK_DIR/$e.status")" = published ] && echo "$e"
done)
if [ -n "$PUBLISHED_EXTENSIONS" ]; then
  printf '%s\n' $PUBLISHED_EXTENSIONS | xargs -P "$MAX_JOBS" -I{} bash -c 'check_compat {}'
fi

for NAME in in_app_console $EXTENSIONS; do
  echo ""
  echo -e "${BOLD}[$NAME]${RESET}"
  LOCAL=$(local_dir "$NAME")
  NEW=$(pubspec_version "$LOCAL")

  case $(cat "$WORK_DIR/$NAME.status") in
    unpublished) ok "not on pub.dev yet, $NEW is the first version"; continue ;;
    error) fail "could not download the published version from pub.dev"; continue ;;
  esac

  OLD=$(pubspec_version "$WORK_DIR/$NAME")
  LEVEL=$(bump_level "$OLD" "$NEW")
  echo "  published $OLD → local $NEW ($LEVEL)"

  if [ "$LEVEL" = lower ]; then
    fail "local version $NEW is lower than published $OLD"
  elif diff -rq -x .DS_Store "$WORK_DIR/$NAME/lib" "$LOCAL/lib" > /dev/null; then
    ok "lib/ is unchanged"
  elif [ "$LEVEL" = none ]; then
    fail "lib/ changed but the version is still $OLD"
  else
    ok "lib/ changed and the version was bumped"
  fi

  if [ "$NAME" = in_app_console ]; then
    for EXT in $PUBLISHED_EXTENSIONS; do
      EXT_REF="$EXT $(pubspec_version "$WORK_DIR/$EXT")"
      case $(cat "$WORK_DIR/$EXT.compat" 2>/dev/null) in
        ok) ok "published $EXT_REF compiles" ;;
        broken)
          if [ "$LEVEL" = major ]; then
            ok "published $EXT_REF does not compile: breaking, covered by the major bump"
          else
            fail "published $EXT_REF does not compile: breaking, but the bump is $LEVEL, not major"
          fi
          grep -E '^ *error ' "$WORK_DIR/$EXT.log" | sed 's/^ */        /'
          ;;
        *)
          fail "could not analyze published $EXT_REF"
          tail -5 "$WORK_DIR/$EXT.log" | sed 's/^/        /'
          ;;
      esac
    done
  elif [ "$(core_major "$WORK_DIR/$NAME")" != "$(core_major "$LOCAL")" ]; then
    if [ "$LEVEL" = major ]; then
      ok "requires a new in_app_console major, covered by the major bump"
    else
      fail "requires a new in_app_console major, but the bump is $LEVEL, not major"
    fi
  fi
done

echo ""
echo "Published sources: $WORK_DIR/<package>/lib"
echo -e "${BOLD}========================================"
if [ "$FAIL" -eq 0 ]; then
  echo -e "${GREEN}${BOLD}✅  Version bumps match the detected changes ($PASS/$PASS checks passed)${RESET}"
else
  echo -e "${RED}${BOLD}❌  $FAIL check(s) failed, $PASS passed${RESET}"
fi
echo -e "${BOLD}========================================${RESET}"

[ "$FAIL" -eq 0 ]

# shellcheck shell=sh
# Version helpers. POSIX sh: used on the host and inside the guard containers (Alpine).

# version_of <image-or-tag>: the dotted number in a tag. "x/jellyfin:12.4ubu2604-ls60" -> 12.4, "cpu-1.9.4" -> 1.9.4
version_of() { printf '%s\n' "${1##*:}" | sed -nE 's/^[^0-9]*([0-9]+(\.[0-9]+)*).*/\1/p'; }

# version_le <a> <b>: a <= b
version_le() { [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n 1)" = "$1" ]; }

# major <version>
major() { echo "${1%%.*}"; }

# reviewed <image:tag> <reviewed.txt>: succeeds if this release line has been reviewed, explains if not.
reviewed() {
  _image="${1%:*}"; _version="$(version_of "$1")"
  _rule="$(awk -v image="$_image" '$1 == image { print $2, $3 }' "$2")"
  if [ -z "$_rule" ]; then echo "$_image is not listed in upgrades/reviewed.txt"; return 1; fi
  if [ -z "$_version" ]; then echo "$1 has no version number in its tag"; return 1; fi
  case "${_rule% *}" in
    major) _line="$(major "$_version")" ;;
    minor) _line="$(echo "$_version" | cut -d. -f1,2)" ;;
    *) echo "upgrades/reviewed.txt: unknown scope for $_image"; return 1 ;;
  esac
  version_le "$_line" "${_rule#* }" && return 0
  echo "$1: release $_line has not been reviewed yet (reviewed up to ${_rule#* }). See upgrades/reviewed.txt"
  return 1
}

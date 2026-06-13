#!/bin/bash

# Compare host apps in /Applications with install records in ~/.enscape_installed.
# Exit 0 if any host app has no record (new). Exit 1 if all host apps are recorded.

set -euo pipefail

current_user=$(who | grep -m1 console | awk '{print $1}')
if [[ -z "$current_user" ]]; then
	exit 1
fi

INSTALLED_DIR="/Users/${current_user}/.enscape_installed"

extract_version() {
	local product="$1"
	local app="$2"
	local name

	case "$product" in
		archicad)
			name=$(basename "$app" .app | tr '[:upper:]' '[:lower:]')
			echo "${name#archicad }"
			;;
		sketchup)
			name=$(basename "$(dirname "$app")" | tr '[:upper:]' '[:lower:]')
			echo "${name#sketchup }"
			;;
		vectorworks)
			name=$(basename "$app" .app | tr '[:upper:]' '[:lower:]')
			echo "${name#vectorworks }"
			;;
		rhino)
			name=$(basename "$app" .app | tr '[:upper:]' '[:lower:]')
			name="${name#rhinoceros }"
			echo "${name#rhino }"
			;;
	esac
}

check_for_apps() {
	local product="$1"
	shift
	local app version marker

	while IFS= read -r app; do
		[[ -z "$app" ]] && continue
		version="$(extract_version "$product" "$app")"
		marker="${INSTALLED_DIR}/installed for ${product} ${version}"
		if [[ ! -e "$marker" ]]; then
			exit 0
		fi
	done < <(find /Applications -maxdepth 4 -type d "$@" 2>/dev/null | sort -u)
}

check_for_apps archicad -iname "archicad *.app"
check_for_apps sketchup -iname "sketchup.app"
check_for_apps vectorworks -regex '.*/Vectorworks [0-9][0-9][0-9][0-9]\.app$'
check_for_apps rhino \( -iname "rhinoceros *.app" -o -iname "rhino *.app" \)

exit 1

#!/bin/bash

# logs enscape installations per host apps present on the system
set -euo pipefail

INSTALLED_DIR="/Users/Shared/.enscape_installed"

mkdir -p "$INSTALLED_DIR"
chmod 0777 "$INSTALLED_DIR"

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

touch_for_apps() {
	local product="$1"
	shift
	local app version marker

	while IFS= read -r app; do
		[[ -z "$app" ]] && continue
		version="$(extract_version "$product" "$app")"
		marker="${INSTALLED_DIR}/installed for ${product} ${version}"
		touch "$marker"
		echo "$marker"
	done < <(find /Applications -maxdepth 4 -type d "$@" 2>/dev/null | sort -u)
}

touch_for_apps archicad -iname "archicad *.app"
touch_for_apps sketchup -iname "sketchup.app"
touch_for_apps vectorworks -regex '.*/Vectorworks [0-9][0-9][0-9][0-9]\.app$'
touch_for_apps rhino \( -iname "rhinoceros *.app" -o -iname "rhino *.app" \)

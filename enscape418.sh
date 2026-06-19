#!/bin/bash
set -euo pipefail
shopt -s nullglob
shopt -s nocaseglob

## Setup Logging
echo "=== Enscape install started: $(date) ===" >> /tmp/enscapeinstall.log
exec >> /tmp/enscapeinstall.log 2>&1

MACMANAGE="/Library/Addigy/macmanage/MacManage.app/Contents/MacOS/MacManage"

notify_user() {
	"$MACMANAGE" action=notify title="$1" description="$2" timeout=60 forefront=true
}

## CONDITION CHECKS

#====required_architecture====#
if sysctl -n machdep.cpu.brand_string | grep -iq Apple; then
	echo "Device is Apple Silicon architecture"
else
	echo "Device is Intel architecture"
    notify_user "Enscape Not Available" \
	"This is for Apple Silicon Macs only. Your Mac has an Intel processor and cannot install this update. Please contact your IT administrator."
	exit 1
fi

#====process_not_running====#
# Set the variables
proc1="Archicad"
proc2="Vectorworks"
proc3="SketchUp"
proc4="Rhinoceros"
ansibledir="/Library/Addigy/ansible/packages/Enscape 4.18.1 (4.18.1)"

# Check to see if any of those processes are running
for pname in "$proc1" "$proc2" "$proc3" "$proc4"
do
	if pgrep -i -x "$pname" >/dev/null; then
    	echo "$pname is running"
        notify_user "Enscape Installation Paused" \
		"$pname is currently running. Please quit all $pname sessions completely and try again."
    	exit 1
	else
    	echo "$pname not running. proceeding with installation..."
	fi
done

# Notify user that installation is starting
if ! notify_user "Enscape Installation Starting" \
	"IMPORTANT! Computer will restart at the end of installation."; then
    echo "Installation Starting"
fi

## UNLOAD ALL CHAOS SERVICES
# Get the current user logged into the console
current_user=$(who | grep -m1 console | awk '{print $1}')

# Check if the current user was successfully retrieved
if [ -n "$current_user" ]; then
    
    # Get the user ID of the current user and unload the LaunchAgent
    user_id=$(id -u "$current_user")
    uhome=$(eval echo ~"$current_user")
    if launchctl bootout gui/$user_id /Library/LaunchAgents/com.chaos_group.vrol.plist >/dev/null 2>&1; then
        echo "Successfully unloaded com.chaos_group.vrol.plist for user $current_user"
    fi
    if launchctl bootout gui/$user_id /Library/LaunchAgents/com.chaos.ula.plist >/dev/null 2>&1; then
        echo "Successfully unloaded com.chaos.ula.plist for user $current_user"
    fi
    if launchctl bootout gui/$user_id $uhome/Library/LaunchAgents/CCBService.plist >/dev/null 2>&1; then
        echo "Successfully unloaded CCBService.plist for user $current_user"
    fi
    if launchctl bootout gui/$user_id /Library/LaunchAgents/CCBService.plist >/dev/null 2>&1; then
        echo "Successfully unloaded general CCBService for user $current_user"
    fi

else
    echo "No console user found."
fi

# Pause briefly to ensure commands complete
sleep 2

## REMOVE EXISTING INSTALLATIONS
# Get list of users with UID between 400 and 999
userlist=$(dscl . -list /Users UniqueID | awk '$2 >= 400 && $2 < 1000 { print $1 }')

for user1 in $userlist; do
    # Use tilde expansion to find home folder (safer, handles spaces)
    userhome=$(eval echo ~"$user1")
    
    # Directory/file patterns to delete
    # Disable nullglob here: if every glob fails to match, nullglob leaves patterns unset
    # and set -u triggers "patterns[@]: unbound variable" on the loop below.
    shopt -u nullglob
    patterns=(
        /Applications/Chao*
        /Library/Application\ Support/Chao*
        /Library/Chao*
        /Library/LaunchAgents/com.chao*
        /Library/LaunchAgents/CCBSer*
        $userhome/.Chao*
        $userhome/Ensca*
        $userhome/.Ensca*
        $userhome/Library/Application\ Support/Chao*
        $userhome/Library/Caches/Ensca*
        $userhome/Library/Preferences/Ensca*
        $userhome/Library/Logs/Ensca*
        $userhome/Library/LaunchAgents/CCBSer*
        $userhome/Applications/Chao*
    )
    shopt -s nullglob

    # Remove matched directories/files
    for k in "${patterns[@]}"; do
		if [ -e "$k" ]; then 
			rm -rf "$k"
        	echo "$k removed"
		fi
	done
done

## INSTALLATION
#====Install====#
cd "$ansibledir"
tar -zxf enscape_4_18_1.tar.gz
/usr/bin/hdiutil attach Enscape-4.18.1.1579.dmg -nobrowse

cat <<EOF > "$ansibledir/enscape418_install_script.sh"
#!/bin/bash

su AddigySSH -c 'sudo "/Volumes/Enscape Installer/Enscape Installer.app/Contents/MacOS/Enscape.Installer" -gui=0 -configFile="/Library/Addigy/ansible/packages/Enscape 4.18.1 (4.18.1)/enscape_config3.xml" -quiet=1'
EOF

sh "$ansibledir/enscape418_install_script.sh"

/usr/bin/hdiutil detach -force "/Volumes/Enscape Installer"

# Reset Enscape folder permissions
chmod -R 0777 /Library/Chaos
chmod -R 0777 /Applications/Chaos

# Install Cosmos Browser
tar -zxf Cosmosbrowser20260610.tar.gz
/usr/sbin/installer -pkg "$ansibledir/Cosmosbrowser20260610.pkg" -target /

# Set lic server
su $current_user -c '/Library/Chaos/Enscape/tools/setvrlservice.app/Contents/MacOS/setvrlservice -cloud-server'

# Set cosmos working dir
working_dir="/Users/Shared/Enscape/ChaosCosmos"
mkdir -p "$working_dir"
chown -R "$current_user" "$working_dir"
chmod 0777 "$working_dir"

# Reset user library folders
userlist=($(dscl . -list /Users UniqueID | awk '$2 >= 500 && $2 < 1000 { print $1 }'))

for user1 in "${userlist[@]}"; do
    userhome=$(dscl . -read "/Users/${user1}" NFSHomeDirectory 2>/dev/null | awk '{ print $2 }')
    if [[ -n "$userhome" ]]; then
        target_dir1="${userhome}/Library/Application Support/McNeel"
        target_dir2="${userhome}/Library/Application Support/SketchUp 2026"
        if [[ -d "$target_dir1" ]]; then
            chown -R "$user1" "$target_dir1"
            echo "Set ownership of $target_dir1 to $user1"
        fi
        if [[ -d "$target_dir2" ]]; then
            chown -R "$user1" "$target_dir2"
            echo "Set ownership of $target_dir2 to $user1"
        fi
    fi
done

# Log Enscape Installs
INSTALLED_DIR="/Users/$current_user/.enscape_installed"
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

# Finish and Restart
if ! notify_user "Enscape Installation is Completed" \
	"Enscape installation for $current_user has completed successfully. Computer will now restart. Click OK to restart now."; then
    echo "Restarting computer..."
    shutdown -r now
fi
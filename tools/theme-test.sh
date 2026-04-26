#!/bin/bash
#
# This script tests various Plymouth splash screen modes.
#

# Global Toggle: Set DEBUG=true to enable verbose output and file logging.
: "${DEBUG:=false}"
readonly DEBUG_LOG="/var/log/plymouth-debug.log"

# Ensure Plymouth quits on script termination or interrupt.
trap "plymouth quit; exit" INT TERM EXIT

#######################################
# Log debug messages to stderr if DEBUG is true.
# Arguments:
#   Message string.
#######################################
log_debug() {
	if [[ "${DEBUG}" == "true" ]]; then
		printf "[DEBUG] %s\n" "$*" >&2
	fi
}

#######################################
# Display usage information.
# Outputs:
#   Writes usage instructions to stdout.
#######################################
show_help() {
	cat << EOF
Usage: $(basename "$0") [MODE]

Note: Root privileges are required for all modes except 'help'.

Available MODES:
	all       Run a sequence of splash, message, and password prompt.
	splash    Show the standard boot splash (default).
	password  Show the password input dialog.
	message   Show a text message overlay.
	upgrade   Show the splash in system-upgrade mode.
	question  Show a Yes/No question prompt.
	help      Show this help message.

Example:
	./$(basename "$0") message
	sudo ./$(basename "$0") all
EOF
}

#######################################
# Initialize or restart the plymouth daemon.
# Outputs:
#   Restarts plymouthd.
#######################################
prepare_daemon() {
	log_debug "Stopping existing plymouth daemon..."
	plymouth quit 2>/dev/null
	
	if [[ "${DEBUG}" == "true" ]]; then
		log_debug "Starting plymouthd in debug mode..."
		log_debug "Log file: ${DEBUG_LOG}"
		plymouthd --debug --debug-file="${DEBUG_LOG}"
	else
		plymouthd
	fi
}

#######################################
# Show the standard splash screen.
#######################################
run_splash() {
	log_debug "Executing: plymouth --show-splash"
	printf "%s\n" "--> Displaying standard splash..."
	plymouth --show-splash
}

#######################################
# Display a message overlay.
#######################################
run_message() {
	log_debug "Executing: plymouth display-message"
	printf "%s\n" "--> Displaying message..."
	plymouth display-message --text "Test Message 4K"
}

#######################################
# Prompt for a password.
#######################################
run_password() {
	log_debug "Executing: plymouth ask-for-password"
	printf "%s\n" "--> Prompting for password..."
	plymouth ask-for-password --prompt "Enter Password"
}

#######################################
# Main execution logic.
# Handles mode selection and ensures root privileges only when necessary.
# Globals:
#   EUID
# Arguments:
#   mode: String determining which test to run.
#######################################
main() {
	local mode="${1:-splash}"

	if [[ "${mode}" == "help" ]]; then
		show_help
		exit 0
	fi

	# Check for root privileges and preserve DEBUG variable during sudo.
	if [[ "${EUID}" -ne 0 ]]; then
		log_debug "Elevating privileges via sudo..."
		exec sudo DEBUG="${DEBUG}" "$0" "$@"
	fi

	prepare_daemon

	case "${mode}" in
		"all")
			printf "Starting complete test sequence...\n"
			run_splash
			sleep 3
			run_message
			sleep 3
			run_password
			sleep 4
			;;
		"password")
			run_splash
			sleep 1
			run_password
			sleep 4
			;;
		"message")
			run_splash
			run_message
			sleep 5
			;;
		"upgrade")
			printf "%s\n" "--> Mode: System Upgrade"
			plymouth change-mode --system-upgrade
			plymouth --show-splash
			plymouth display-message --text "System Update in Progress (Simulation)..."
			sleep 8
			;;
		"question")
			run_splash
			printf "%s\n" "--> Displaying question..."
			plymouth ask-question --prompt "Do you want to restart? (Y/N)"
			sleep 4
			plymouth display-message --text "Choice registered. Please wait..."
			sleep 3
			;;
		"splash")
			run_splash
			sleep 8
			;;
		*)
			printf "Unknown mode: %s\n" "${mode}" >&2
			show_help
			exit 1
			;;
	esac
}

main "$@"


# vim: ts=4 sw=4 noet:
# kate: space-indent off; indent-width 4; mixed-indent off;

#!/bin/bash
#
# This script tests various Plymouth splash screen modes.
#

# Global Toggle: Set DEBUG=true to enable verbose output and file logging.
: "${DEBUG:=false}"
export DEBUG
readonly DEBUG
readonly DEBUG_LOG="/var/log/plymouth-debug.log"

#######################################
# Clean up the plymouth daemon on exit or interrupt.
# Outputs:
#   None.
#######################################
cleanup() {
	plymouth quit 2>/dev/null || true
}

#######################################
# Log debug messages to stderr if DEBUG is true.
# Globals:
#   DEBUG
# Arguments:
#   Message string.
# Outputs:
#   Writes formatted debug message to stderr.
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
	local script_name="${0##*/}"
	cat <<EOF
Usage: ${script_name} [MODE]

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
	./${script_name} message
	sudo ./${script_name} all
EOF
}

#######################################
# Initialize or restart the plymouth daemon.
# Globals:
#   DEBUG
#   DEBUG_LOG
# Outputs:
#   Writes error messages to stderr on failure.
#######################################
prepare_daemon() {
	log_debug "Stopping existing plymouth daemon..."
	plymouth quit 2>/dev/null || true

	local daemon_args=()
	if [[ "${DEBUG}" == "true" ]]; then
		log_debug "Starting plymouthd in debug mode..."
		log_debug "Log file: ${DEBUG_LOG}"
		daemon_args=(--debug --debug-file="${DEBUG_LOG}")
	fi

	if ! plymouthd "${daemon_args[@]}"; then
		printf "Error: Failed to start plymouthd.\n" >&2
		exit 1
	fi
}

#######################################
# Show the standard splash screen.
# Outputs:
#   Writes status to stdout.
#######################################
run_splash() {
	log_debug "Executing: plymouth --show-splash"
	printf "%s\n" "--> Displaying standard splash..."
	plymouth --show-splash
}

#######################################
# Display a message overlay.
# Outputs:
#   Writes status to stdout.
#######################################
run_message() {
	log_debug "Executing: plymouth display-message"
	printf "%s\n" "--> Displaying message..."
	plymouth display-message --text "Test Message 4K"
}

#######################################
# Prompt for a password.
# Outputs:
#   Writes status to stdout.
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
#   DEBUG
# Arguments:
#   mode: String determining which test to run.
# Outputs:
#   Writes progress to stdout and errors to stderr.
# Returns:
#   0 on success, 1 on unknown mode.
#######################################
main() {
	local mode="${1:-splash}"

	case "${mode}" in
		help|-h|--help)
			show_help
			exit 0
			;;
		all|password|message|upgrade|question|splash)
			;;
		*)
			printf "Unknown mode: %s\n" "${mode}" >&2
			show_help
			exit 1
			;;
	esac

	# Check for root privileges and preserve DEBUG variable during sudo.
	if (( EUID != 0 )); then
		log_debug "Elevating privileges via sudo..."
		exec sudo -E "$(realpath "$0")" "$@"
	fi

	trap cleanup INT TERM EXIT
	prepare_daemon

	case "${mode}" in
		all)
			printf "Starting complete test sequence...\n"
			run_splash
			sleep 3
			run_message
			sleep 3
			run_password
			sleep 4
			;;
		password)
			run_splash
			sleep 1
			run_password
			sleep 4
			;;
		message)
			run_splash
			run_message
			sleep 5
			;;
		upgrade)
			printf "%s\n" "--> Mode: System Upgrade"
			plymouth change-mode --system-upgrade
			plymouth --show-splash
			plymouth display-message \
				--text "System Update in Progress (Simulation)..."
			sleep 8
			;;
		question)
			run_splash
			printf "%s\n" "--> Displaying question..."
			plymouth ask-question --prompt "Do you want to restart? (Y/N)"
			sleep 4
			plymouth display-message --text "Choice registered. Please wait..."
			sleep 3
			;;
		splash)
			run_splash
			sleep 8
			;;
	esac
}

main "$@"


# vim: ts=4 sw=4 noet:
# kate: space-indent off; indent-width 4; mixed-indent off;

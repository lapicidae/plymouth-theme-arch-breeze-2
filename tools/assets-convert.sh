#!/bin/bash
#
# Convert SVG files to PNG with optional output directory and link handling.
#

# Global configuration
readonly DEFAULT_DPI=300

#######################################
# Display usage information and exit.
# Globals:
#   DEFAULT_DPI
# Arguments:
#   exit_code: Optional exit status (default: 1).
# Outputs:
#   Writes usage instructions to stdout.
#######################################
usage() {
	local exit_code="${1:-1}"
	local script_name="${0##*/}"
	cat <<EOF
Usage: ${script_name} <HEIGHT> <FILE_PATTERN> [OPTIONS]

Arguments:
	HEIGHT          Mandatory positive output height in pixels.
	FILE_PATTERN    Shell pattern or file path for input SVGs (e.g., "*.svg").

Options:
	-h              Show this help message and exit.
	-d DPI          Set the output DPI (default: ${DEFAULT_DPI}).
	-o DIR          Set output directory (default: same as input).
	-f              Force overwrite if destination file exists.
	-s              Follow symbolic links (default: ignored).

Example:
	$ ${script_name} 512 "*.svg" -o ./build -s
EOF
	exit "${exit_code}"
}

#######################################
# Convert matching SVG files to PNG using inkscape.
# Arguments:
#   height: Output height in pixels.
#   dpi: Output DPI.
#   out_dir: Output directory (empty for same directory as input).
#   force_overwrite: Whether to overwrite existing PNGs ('true'/'false').
#   follow_links: Whether to follow symlinks ('true'/'false').
#   patterns: Input file paths or glob patterns.
# Outputs:
#   Writes progress to stdout and errors to stderr.
# Returns:
#   0 on success, 1 if no files were converted or inkscape failed.
#######################################
convert_assets() {
	local height="$1"
	local dpi="$2"
	local out_dir="$3"
	local force_overwrite="$4"
	local follow_links="$5"
	shift 5
	local patterns=("$@")
	local files=()
	local pattern matched file
	local file_found='false'
	local had_error='false'

	for pattern in "${patterns[@]}"; do
		if [[ -e "${pattern}" || -L "${pattern}" ]]; then
			files+=("${pattern}")
		else
			mapfile -t matched < <(compgen -G "${pattern}" || true)
			if (( ${#matched[@]} > 0 )); then
				files+=("${matched[@]}")
			fi
		fi
	done

	if ! command -v inkscape &> /dev/null; then
		printf "Error: inkscape is not installed.\n" >&2
		return 1
	fi

	if [[ -n "${out_dir}" ]]; then
		mkdir -p "${out_dir}"
	fi

	for file in "${files[@]}"; do
		# Ignore symbolic links unless allowed (check before -e for broken links).
		if [[ -L "${file}" && "${follow_links}" == 'false' ]]; then
			printf "Skipping link: %s (Use -s to include symbolic links)\n" \
				"${file}"
			continue
		fi

		[[ -e "${file}" ]] || continue

		file_found='true'
		local base_name="${file##*/}"
		base_name="${base_name%.svg}.png"

		local output_path
		if [[ -n "${out_dir}" ]]; then
			output_path="${out_dir%/}/${base_name}"
		else
			output_path="${file%.svg}.png"
		fi

		if [[ -e "${output_path}" && "${force_overwrite}" == 'false' ]]; then
			printf "Skipping: %s (Exists: %s). Use -f to overwrite.\n" \
				"${file}" "${output_path}"
			continue
		fi

		printf "Processing: %s -> %s (Height: %dpx)\n" \
			"${file}" "${output_path}" "${height}"

		if ! inkscape "${file}" \
				--export-type=png \
				--export-filename="${output_path}" \
				--export-height="${height}" \
				--export-dpi="${dpi}"; then
			printf "Error: Failed to convert %s\n" "${file}" >&2
			had_error='true'
		fi
	done

	if [[ "${file_found}" == 'false' ]]; then
		printf "Error: No matching SVG files (or only ignored links) found.\n" >&2
		return 1
	fi

	if [[ "${had_error}" == 'true' ]]; then
		return 1
	fi

	return 0
}

#######################################
# Parse CLI arguments and invoke asset conversion.
# Globals:
#   DEFAULT_DPI
# Arguments:
#   CLI arguments passed to the script.
# Outputs:
#   Writes errors to stderr.
# Returns:
#   Exit status from convert_assets or 1 on invalid arguments.
#######################################
main() {
	local dpi="${DEFAULT_DPI}"
	local out_dir=""
	local height=""
	local force_overwrite='false'
	local follow_links='false'
	local input_patterns=()

	if [[ "${1:-}" == '-h' || "${1:-}" == '--help' ]]; then
		usage 0
	fi

	if (( $# < 2 )); then
		usage 1
	fi

	height="$1"
	if [[ ! "${height}" =~ ^[1-9][0-9]*$ ]]; then
		printf "Error: Invalid HEIGHT (must be a positive integer).\n" >&2
		usage 1
	fi
	shift

	while (( $# > 0 )); do
		case "$1" in
			-h|--help)
				usage 0
				;;
			-d)
				if (( $# < 2 )); then
					printf "Error: %s requires an argument.\n" "$1" >&2
					usage 1
				fi
				dpi="$2"
				shift 2
				;;
			-o)
				if (( $# < 2 )); then
					printf "Error: %s requires an argument.\n" "$1" >&2
					usage 1
				fi
				out_dir="$2"
				shift 2
				;;
			-f)
				force_overwrite='true'
				shift
				;;
			-s)
				follow_links='true'
				shift
				;;
			-*)
				printf "Unknown option: %s\n" "$1" >&2
				usage 1
				;;
			*)
				input_patterns+=("$1")
				shift
				;;
		esac
	done

	if [[ ! "${dpi}" =~ ^[1-9][0-9]*$ ]]; then
		printf "Error: Invalid DPI (must be a positive integer).\n" >&2
		usage 1
	fi

	if (( ${#input_patterns[@]} == 0 )); then
		usage 1
	fi

	convert_assets \
		"${height}" "${dpi}" "${out_dir}" \
		"${force_overwrite}" "${follow_links}" "${input_patterns[@]}"
}

main "$@"


# vim: ts=4 sw=4 noet:
# kate: space-indent off; indent-width 4; mixed-indent off;

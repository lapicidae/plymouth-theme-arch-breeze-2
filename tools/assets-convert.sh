#!/bin/bash
#
# Convert SVG files to PNG with optional output directory and link handling.
#

# Global configuration
readonly DEFAULT_DPI=300

# Standard usage information using Here-Doc
usage() {
	cat <<EOF
Usage: $(basename "$0") <HEIGHT> <FILE_PATTERN> [OPTIONS]

Arguments:
	HEIGHT          Mandatory output height in pixels.
	FILE_PATTERN    Shell pattern for input files (e.g., "*.svg").

Options:
	-h              Show this help message and exit.
	-d DPI          Set the output DPI (default: $DEFAULT_DPI).
	-o DIR          Set output directory (default: same as input).
	-f              Force overwrite if destination file exists.
	-s              Follow symbolic links (default: ignored).

Example:
	$ $(basename "$0") 512 "*.svg" -o ./build -s
EOF
	exit 1
}

# Main conversion logic
convert_assets() {
	local height="$1"
	local dpi="$2"
	local out_dir="$3"
	local force_overwrite="$4"
	local follow_links="$5"
	shift 5
	local files=("$@")
	local file_found=false

	if ! command -v inkscape &> /dev/null; then
		printf "Error: inkscape is not installed.\n" >&2
		exit 1
	fi

	if [[ -n "$out_dir" ]]; then
		mkdir -p "$out_dir"
	fi

	for file in "${files[@]}"; do
		# Check if file exists
		[[ -e "$file" ]] || continue

		# Ignore symbolic links unless explicitly allowed
		if [[ -L "$file" && "$follow_links" = false ]]; then
			printf "Skipping link: %s (Use -s to include symbolic links)\n" "$file"
			continue
		fi

		file_found=true
		local base_name
		base_name=$(basename "${file%.svg}.png")
		
		local output_path
		if [[ -n "$out_dir" ]]; then
			output_path="${out_dir%/}/$base_name"
		else
			output_path="${file%.svg}.png"
		fi

		# Overwrite logic
		if [[ -e "$output_path" && "$force_overwrite" = false ]]; then
			printf "Skipping: %s (Exists: %s). Use -f to overwrite.\n" "$file" "$output_path"
			continue
		fi

		printf "Processing: %s -> %s (Height: %dpx)\n" "$file" "$output_path" "$height"

		if ! inkscape "$file" \
				--export-type=png \
				--export-filename="$output_path" \
				--export-height="$height" \
				--export-dpi="$dpi"; then
			printf "Error: Failed to convert %s\n" "$file" >&2
		fi
	done

	if [[ "$file_found" = false ]]; then
		printf "Error: No matching SVG files (or only ignored links) found.\n" >&2
	fi
}

main() {
	local dpi="$DEFAULT_DPI"
	local out_dir=""
	local height=""
	local force_overwrite=false
	local follow_links=false
	local input_patterns=()

	if [[ $# -lt 2 ]]; then
		usage
	fi

	height="$1"
	[[ "$height" =~ ^[0-9]+$ ]] || { printf "Error: Invalid HEIGHT.\n" >&2; usage; }
	shift

	# Parse flags and patterns
	while [[ $# -gt 0 ]]; do
		case "$1" in
			-h) usage ;;
			-d) dpi="$2"; shift 2 ;;
			-o) out_dir="$2"; shift 2 ;;
			-f) force_overwrite=true; shift ;;
			-s) follow_links=true; shift ;;
			-*) printf "Unknown option: %s\n" "$1" >&2; usage ;;
			*) input_patterns+=("$1"); shift ;;
		esac
	done

	[[ ${#input_patterns[@]} -gt 0 ]] || usage

	convert_assets "$height" "$dpi" "$out_dir" "$force_overwrite" "$follow_links" "${input_patterns[@]}"
}

main "$@"


# vim: ts=4 sw=4 noet:
# kate: space-indent off; indent-width 4; mixed-indent off;

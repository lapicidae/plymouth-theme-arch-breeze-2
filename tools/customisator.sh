#!/bin/bash
#
# Arch Breeze Plymouth Theme Configurator
#

readonly THEME_NAME='arch-breeze-2'
readonly THEME_DIR="/usr/share/plymouth/themes/${THEME_NAME}"
readonly ASSETS_DIR="${THEME_DIR}/assets"
readonly OVERWRITE_DIR="${ASSETS_DIR}/overwrite"
readonly DRY_RUN=${DRY_RUN:-0}

# Color definitions
readonly CLR_RESET='\e[0m'
readonly CLR_PRIMARY='\e[1;34m'
readonly CLR_SUCCESS='\e[1;32m'
readonly CLR_ERROR='\e[1;31m'
readonly CLR_WARNING='\e[1;33m'
readonly CLR_ACTION='\e[1;36m'
readonly CLR_DIM='\e[2m'

# Privilege elevation check
if [[ $(id -u) -ne 0 ]]; then
	exec sudo -E "$(realpath "$0")" "$@"
fi

#######################################
# Checks if the current framebuffer is 2160p.
# Returns:
#   0 if 4K, 1 otherwise.
#######################################
is_2160p() {
	local res
	local fb_file='/sys/class/graphics/fb0/virtual_size'
	if [[ -f "${fb_file}" ]]; then
		read -r res < "${fb_file}" 2>/dev/null
		[[ "${res}" =~ ,2160$ ]] && return 0
	fi
	return 1
}

# Hardware state
SYSTEM_IS_2160P=0
is_2160p && SYSTEM_IS_2160P=1
readonly SYSTEM_IS_2160P

#######################################
# Evaluates if the current menu resolution matches the hardware default.
# Returns:
#   0 if matching, 1 otherwise.
#######################################
is_active_default() {
	{ (( SYSTEM_IS_2160P )) && [[ "${RES_FOLDER}" == "2160p" ]]; } || \
	{ (( ! SYSTEM_IS_2160P )) && [[ "${RES_FOLDER}" == "default" ]]; }
}

#######################################
# Configures a specific asset category (e.g., logo, spinner).
# Arguments:
#   Asset prefix string.
#######################################
configure_asset() {
	local prefix="$1"
	local target_name="${prefix}.png"
	local target_path="${OVERWRITE_DIR}/${target_name}"
	local files=()
	local current_link=""
	local is_broken_link=0

	# Detect existing link and resolve absolute path
	if [[ -L "${target_path}" ]]; then
		current_link=$(readlink -f -- "${target_path}" 2>/dev/null || true)
		[[ -z "${current_link}" ]] && is_broken_link=1
	fi

	# Gather variants
	shopt -s nullglob
	[[ -f "${source_path}/${prefix}.png" ]] && files+=("${prefix}.png")
	for file in "${source_path}/${prefix}"_*.png; do
		files+=("${file##*/}")
	done
	shopt -u nullglob

	[[ ${#files[@]} -le 1 ]] && return

	printf "\n%b==>%b Configure %b%s%b:\n" \
		"${CLR_PRIMARY}" "${CLR_RESET}" "${CLR_ACTION}" "${prefix}" "${CLR_RESET}"

	# Diagnostic for broken symlinks
	if (( is_broken_link )); then
		local raw_target
		local diag_target
		raw_target=$(readlink -- "${target_path}" 2>/dev/null || echo "unknown")
		diag_target="${OVERWRITE_DIR}/${raw_target}"
		if command -v realpath >/dev/null; then
			diag_target=$(realpath -m "${diag_target}" 2>/dev/null || echo "${diag_target}")
		fi
		printf "  %b[!] Warning: Current symlink is broken%b\n" "${CLR_ERROR}" "${CLR_RESET}"
		printf "      %bPoints to missing file: %s%b\n" "${CLR_DIM}" "${diag_target}" "${CLR_RESET}"
	fi

	# Render Menu
	for i in "${!files[@]}"; do
		local display_name="${files[$i]}"
		local status_label=""
		local expected_path
		expected_path=$(readlink -f -- "${source_path}/${files[$i]}" 2>/dev/null || true)

		[[ "${display_name}" == "${prefix}.png" ]] && display_name="${display_name} (default)"

		if [[ -n "${expected_path}" && "${current_link}" == "${expected_path}" ]]; then
			status_label="${CLR_SUCCESS}[active]${CLR_RESET}"
			display_name="${CLR_SUCCESS}${display_name}${CLR_RESET}"
		elif [[ -n "${current_link}" && "${current_link}" == *"/${files[$i]}" ]]; then
			local other_res="Standard"
			[[ "${current_link}" == *"2160p"* ]] && other_res="4K"
			status_label="${CLR_WARNING}[active in ${other_res}]${CLR_RESET}"
		elif [[ -z "${current_link}" && ${is_broken_link} -eq 0 && \
						"${display_name}" == "${prefix}.png (default)" ]]; then
			if is_active_default; then
				status_label="${CLR_SUCCESS}[active by default]${CLR_RESET}"
			fi
		fi
		printf "  %2d) %-45b %b\n" "$((i + 1))" "${display_name}" "${status_label}"
	done

	printf "\n"
	read -rp "Select for ${prefix} [Enter to skip]: " choice
	[[ -z "${choice}" ]] && printf "      %bSkipped.%b\n" "${CLR_DIM}" "${CLR_RESET}" && return

	if [[ "${choice}" =~ ^[0-9]+$ ]] && (( choice > 0 && choice <= ${#files[@]} )); then
		local selected_file="${files[$((choice - 1))]}"
		if (( DRY_RUN )); then
			printf "      %b[DRY-RUN] Would update %s → %s%b\n" \
				"${CLR_DIM}" "${prefix}" "${selected_file}" "${CLR_RESET}"
			return
		fi

		mkdir -p "${OVERWRITE_DIR}"
		if [[ "${selected_file}" == "${prefix}.png" ]]; then
			rm -f "${target_path}"
			printf "      %bReset to default: %s%b\n" "${CLR_SUCCESS}" "${prefix}" "${CLR_RESET}"
		else
			local tmp_link="${OVERWRITE_DIR}/.${target_name}.tmp"
			ln -sf "../${RES_FOLDER}/${selected_file}" "${tmp_link}"
			mv -fT "${tmp_link}" "${target_path}" 2>/dev/null || mv -f "${tmp_link}" "${target_path}"
			printf "      %bApplied: %s → %s%b\n" "${CLR_SUCCESS}" "${prefix}" "${selected_file}" "${CLR_RESET}"
		fi
	fi
}

main() {
	# 1. Resolution Selection
	printf "%b==>%b Select base resolution:\n" "${CLR_PRIMARY}" "${CLR_RESET}"
	if (( SYSTEM_IS_2160P )); then
		printf "  1) Standard (default)\n"
		printf "  2) %b4K (2160p) %b(current system match)%b\n" \
			"${CLR_SUCCESS}" "${CLR_DIM}" "${CLR_RESET}"
	else
		printf "  1) %bStandard (default) %b(current system match)%b\n" \
			"${CLR_SUCCESS}" "${CLR_DIM}" "${CLR_RESET}"
		printf "  2) 4K (2160p)\n"
	fi

	read -rp "Choice [1-2]: " res_choice
	RES_FOLDER=$([[ "${res_choice}" == "2" ]] && printf "2160p" || printf "default")
	readonly RES_FOLDER
	readonly source_path="${ASSETS_DIR}/${RES_FOLDER}"

	# Empty-directory and existence validation
	shopt -s nullglob
	local files_check=("${source_path}"/*.png)
	shopt -u nullglob

	if [[ ! -d "${source_path}" ]] || [[ ${#files_check[@]} -eq 0 ]]; then
		printf "%bError: No assets found in '%s'.%b\n" "${CLR_ERROR}" "${source_path}" "${CLR_RESET}"
		exit 1
	fi

	# 2. Asset Discovery (Top-level prefix)
	declare -A seen
	shopt -s nullglob
	for f in "${source_path}"/*.png; do
		local name="${f##*/}"
		local prefix="${name%%_*}"
		seen["${prefix%.png}"]=1
	done
	shopt -u nullglob

	mapfile -t sorted_prefixes < <(printf "%s\n" "${!seen[@]}" | sort)

	for p in "${sorted_prefixes[@]}"; do
		configure_asset "${p}"
	done

	# 3. Finalization
	printf "\n%b==>%b Done. Rebuild initramfs? (y/N): " "${CLR_PRIMARY}" "${CLR_RESET}"
	read -rp "" update_choice
	if [[ "${update_choice}" =~ ^[Yy]$ ]]; then
		if (( DRY_RUN )); then
			printf "      %b[DRY-RUN] Would rebuild initramfs.%b\n" "${CLR_DIM}" "${CLR_RESET}"
		else
			printf "%bUpdating initramfs...%b\n" "${CLR_ACTION}" "${CLR_RESET}"
			plymouth-set-default-theme -R "${THEME_NAME}"
			printf "%bSuccess.%b\n" "${CLR_SUCCESS}" "${CLR_RESET}"
		fi
	fi
}

main "$@"


# vim: ts=4 sw=4 noet:
# kate: space-indent off; indent-width 4; mixed-indent off;

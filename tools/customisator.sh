#!/bin/bash
#
# Arch Breeze 2 Plymouth Theme Configurator
#
# Configures assets for the Arch Breeze 2 Plymouth theme by managing symlinks
# within the theme's asset directory structure.
#


# --- Constants & Globals ---

readonly THEME_NAME='arch-breeze-2'
readonly THEME_DIR="/usr/share/plymouth/themes/${THEME_NAME}"
readonly THEME_SCRIPT="${THEME_DIR}/script"
readonly ASSETS_DIR="${THEME_DIR}/assets"
readonly OVERWRITE_DIR="${ASSETS_DIR}/overwrite"
readonly DRY_RUN="${DRY_RUN:-0}"

# Used to track if any filesystem changes were committed.
CHANGES_MADE=0

# Color definitions for terminal output.
readonly CLR_RESET='\e[0m'
readonly CLR_PRIMARY='\e[1;34m'
readonly CLR_SUCCESS='\e[1;32m'
readonly CLR_ERROR='\e[1;31m'
readonly CLR_WARNING='\e[1;33m'
readonly CLR_ACTION='\e[1;36m'
readonly CLR_DIM='\e[2m'

# Privilege elevation: Ensure the script runs as root.
if [[ "$(id -u)" -ne 0 ]]; then
	exec sudo -E "$(realpath "$0")" "$@"
fi


# --- Helper Section ---

#######################################
# Resolves the absolute path of a symlink or file.
# Arguments:
#   Path to resolve.
# Outputs:
#   Writes the absolute path to stdout.
#######################################
resolve_abs() {
	readlink -f -- "$1" 2>/dev/null || true
}

#######################################
# Checks if the system framebuffer is 2160p (4K).
# Returns:
#   0 if 2160p, 1 otherwise.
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

# Determine system resolution state once.
SYSTEM_IS_2160P=0
is_2160p && SYSTEM_IS_2160P=1
readonly SYSTEM_IS_2160P

#######################################
# Determines if the current folder matches hardware resolution.
# Globals:
#   SYSTEM_IS_2160P
#   RES_FOLDER
# Returns:
#   0 if active, 1 otherwise.
#######################################
is_active_default() {
	{ (( SYSTEM_IS_2160P )) && [[ "${RES_FOLDER}" == "2160p" ]]; } || { ! (( SYSTEM_IS_2160P )) && [[ "${RES_FOLDER}" == "default" ]]; }
}


# --- Core Logic ---

#######################################
# Configures the Dark/Light mode in theme.script.
# Modifies the theme.script file in-place using sed.
# Globals:
#   THEME_SCRIPT
#   DRY_RUN
#   CHANGES_MADE
#######################################
configure_theme_mode() {
    [[ ! -f "${THEME_SCRIPT}" ]] && return

    local current_mode
    current_mode=$(grep -oP 'Theme.Settings.Mode = "\K[^"]+' "${THEME_SCRIPT}")
    
    printf "\n%b==>%b Configure %bTheme Mode%b:\n" "${CLR_PRIMARY}" "${CLR_RESET}" "${CLR_ACTION}" "${CLR_RESET}"
    printf "  Current Mode: %b%s%b\n" "${CLR_PRIMARY}" "${current_mode}" "${CLR_RESET}"
    printf "  1) dark\n  2) light\n"

    while true; do
        read -rp "Select mode [Enter to skip]: " mode_choice
        [[ -z "${mode_choice}" ]] && break

        local new_mode=""
        [[ "${mode_choice}" == "1" ]] && new_mode="dark"
        [[ "${mode_choice}" == "2" ]] && new_mode="light"

        if [[ -z "${new_mode}" ]]; then
            printf "  %bInvalid choice.%b\n" "${CLR_ERROR}" "${CLR_RESET}"
            continue
        fi

        if [[ "${current_mode}" != "${new_mode}" ]]; then
            if (( ! DRY_RUN )); then
                sed -i "s/Theme.Settings.Mode = \".*\";/Theme.Settings.Mode = \"${new_mode}\";/" "${THEME_SCRIPT}"
                CHANGES_MADE=1
            fi
            printf "      %bApplied: %s mode%b\n" "${CLR_SUCCESS}" "${new_mode}" "${CLR_RESET}"
        else
            printf "      %bAlready active.%b\n" "${CLR_DIM}" "${CLR_RESET}"
        fi
        break
    done
}

#######################################
# Applies changes to an asset by creating/removing symlinks.
# Arguments:
#   target_path: Path to the symlink being managed.
#   expected_rel: Relative path the symlink should point to.
#   selected_file: The filename chosen by the user.
# Globals:
#   OVERWRITE_DIR
#   DRY_RUN
#   CHANGES_MADE
#######################################
apply_asset_change() {
	local target_path="$1"
	local expected_rel="$2"
	local selected_file="$3"
	local target_name="${target_path##*/}"

	if (( DRY_RUN )); then
		printf "      %b[DRY-RUN] Would link %s -> %s%b\n" "${CLR_DIM}" "${target_name}" "${selected_file}" "${CLR_RESET}"
		return
	fi

	mkdir -p "${OVERWRITE_DIR}"

	# Check for real file (not a symlink) that needs backup
	if [[ -f "${target_path}" && ! -L "${target_path}" ]]; then
		local backup_path
		backup_path="${target_path}.$(date +%s).bak"
		printf "      %bWarning: Moving real file to %s%b\n" "${CLR_WARNING}" "${backup_path##*/}" "${CLR_RESET}"
		mv -- "${target_path}" "${backup_path}" || return 1
		CHANGES_MADE=1
	fi

	if [[ "${selected_file}" == "${target_name}" ]]; then
		# Reset to default: only a change if the link actually exists
		if [[ -L "${target_path}" ]]; then
			rm -f "${target_path}"
			printf "      %bReset to default.%b\n" "${CLR_SUCCESS}" "${CLR_RESET}"
			CHANGES_MADE=1
		else
			printf "      %bAlready at default.%b\n" "${CLR_DIM}" "${CLR_RESET}"
		fi
	else
		# Applying a new link: only a change if it points somewhere else
		local current_link
		current_link=$(readlink -- "${target_path}" 2>/dev/null || true)
		if [[ "${current_link}" != "${expected_rel}" ]]; then
			local tmp_link="${OVERWRITE_DIR}/.${target_name}.tmp"
			ln -sf "${expected_rel}" "${tmp_link}"
			mv -f "${tmp_link}" "${target_path}"
			printf "      %bApplied: %s%b\n" "${CLR_SUCCESS}" "${selected_file}" "${CLR_RESET}"
			CHANGES_MADE=1
		else
			printf "      %bAlready active.%b\n" "${CLR_DIM}" "${CLR_RESET}"
		fi
	fi
}

#######################################
# Configures a specific asset with prioritized state machine logic.
# Arguments:
#   prefix: The asset prefix (e.g., 'logo' or 'spinner').
# Globals:
#   OVERWRITE_DIR
#   ASSETS_DIR
#   source_path
#   RES_FOLDER
#######################################
configure_asset() {
	local prefix="$1"
	local target_name="${prefix}.png"
	local target_path="${OVERWRITE_DIR}/${target_name}"
	local files=()
	local current_link_abs

	# 1. State & Data Discovery
	current_link_abs=$(resolve_abs "${target_path}")
	local current_link_raw
	current_link_raw=$(readlink -- "${target_path}" 2>/dev/null || true)
	local is_broken_link=0
	[[ -L "${target_path}" && ! -e "${target_path}" ]] && is_broken_link=1

	shopt -s nullglob
	[[ -f "${source_path}/${prefix}.png" ]] && files+=("${prefix}.png")
	for file in "${source_path}/${prefix}"_*.png; do
		files+=("${file##*/}")
	done
	shopt -u nullglob

	[[ "${#files[@]}" -le 1 ]] && return

	# 2. Geometry Calculation
	local term_width
	term_width=$(tput cols 2>/dev/null || printf "80")
	local term_height
	term_height=$(tput lines 2>/dev/null || printf "24")

	local max_val_len=0
	for f in "${files[@]}"; do
		local clean="${f%.png}"
		[[ "${f}" == "${prefix}.png" ]] && clean="${prefix} (default)"
		(( ${#clean} > max_val_len )) && max_val_len=${#clean}
	done

	local total_files=${#files[@]}
	local idx_width=${#total_files}

	# Layout breakdown: idx + ") " (2) + name + space (1) + symbol (1) + buffer (3)
	local multi_col_width=$(( idx_width + 2 + max_val_len + 1 + 1 + 3 ))
	local max_rows=$(( term_height - 8 ))
	local cols=1
	if [[ ${total_files} -gt ${max_rows} && ${term_width} -ge $((multi_col_width * 2)) ]]; then
		cols=$(( term_width / multi_col_width ))
	fi

	printf "\n%b==>%b Configure %b%s%b:\n" "${CLR_PRIMARY}" "${CLR_RESET}" "${CLR_ACTION}" "${prefix}" "${CLR_RESET}"

	# 3. Rendering Loop (Vertical Sorting)
	local i j
	local detected_res=()
	local rows=$(( (total_files + cols - 1) / cols ))

	for (( i=0; i<rows; i++ )); do
		for (( j=0; j<cols; j++ )); do
			local idx=$(( i + j * rows ))
			(( idx >= total_files )) && continue

			local display_name="${files[idx]}"
			local status_label=""
			local row_color=""
			local item_state="none"
			local res_info=""

			local file_path="${source_path}/${display_name}"
			local expected_abs
			expected_abs=$(resolve_abs "${file_path}")

			# Priority-based State Machine
			if [[ -n "${current_link_abs}" && "${current_link_abs}" == "${expected_abs}" ]]; then
				item_state="active"
			elif (( is_broken_link )) && [[ "${display_name}" == "${current_link_raw##*/}" ]]; then
				item_state="broken"
			elif [[ -L "${target_path}" && "${current_link_abs}" == "${ASSETS_DIR}/"* && "${current_link_abs##*/}" == "${display_name}" ]]; then
				item_state="other_res"
				local rel_p="${current_link_abs#"${ASSETS_DIR}/"}"
				res_info="${rel_p%%/*}"

				[[ "${res_info}" == "2160p" ]] && res_info="4K"
				[[ "${res_info}" == "default" ]] && res_info="Std"
				res_info="${res_info:-unknown}"

				local found=0
				for r in "${detected_res[@]}"; do
					[[ "$r" == "$res_info" ]] && found=1 && break
				done
				(( ! found )) && detected_res+=("${res_info}")
			elif [[ ! -e "${target_path}" && "${display_name}" == "${prefix}.png" ]] && is_active_default; then
				item_state="default_active"
			fi

			# Label Mapping
			if (( cols > 1 )); then
				case "${item_state}" in
					"active"|"default_active") status_label="${CLR_SUCCESS}●${CLR_RESET}" ; row_color="${CLR_SUCCESS}" ;;
					"broken")                  status_label="${CLR_ERROR}✖${CLR_RESET}"    ; row_color="${CLR_ERROR}" ;;
					"other_res")               status_label="${CLR_WARNING}○${CLR_RESET}" ; row_color="${CLR_WARNING}" ;;
					*)                         status_label=" " ;;
				esac
			else
				case "${item_state}" in
					"active")         status_label="${CLR_SUCCESS}[active]${CLR_RESET}" ; row_color="${CLR_SUCCESS}" ;;
					"broken")         status_label="${CLR_ERROR}[broken]${CLR_RESET}" ; row_color="${CLR_ERROR}" ;;
					"other_res")      status_label="${CLR_WARNING}[active in ${res_info}]${CLR_RESET}" ; row_color="${CLR_WARNING}" ;;
					"default_active") status_label="${CLR_SUCCESS}[active by default]${CLR_RESET}" ; row_color="${CLR_SUCCESS}" ;;
				esac
			fi

			local clean_name="${display_name%.png}"
			[[ "${display_name}" == "${prefix}.png" ]] && clean_name="${prefix} (default)"

			printf "  %*d) %b%-*s%b %b" "${idx_width}" "$((idx + 1))" "${row_color}" "${max_val_len}" "${clean_name}" "${CLR_RESET}" "${status_label}"

			if (( cols > 1 )); then
				if (( j < cols - 1 && (idx + rows) < total_files )); then
					printf " %b|%b " "${CLR_DIM}" "${CLR_RESET}"
				fi
			else
				printf "\n"
			fi
		done
		[[ cols -gt 1 ]] && printf "\n"
	done

	# 4. Legend
	if (( cols > 1 )); then
		local res_text="other res"
		if (( ${#detected_res[@]} > 0 )); then
			local joined
			printf -v joined '%s, ' "${detected_res[@]}"
			res_text="active in ${joined%, }"
		fi
		printf "  %bLegend:%b  %b●%b active  %b○%b %s  %b✖%b broken\n" "${CLR_ACTION}" "${CLR_RESET}" "${CLR_SUCCESS}" "${CLR_RESET}" "${CLR_WARNING}" "${CLR_RESET}" "${res_text}" "${CLR_ERROR}" "${CLR_RESET}"
	fi

	# 5. Input Handling
	printf "\n"
	while true; do
		local choice
		read -rp "Select for ${prefix} [Enter to skip]: " choice
		[[ -z "${choice}" ]] && printf "      %bSkipped.%b\n" "${CLR_DIM}" "${CLR_RESET}" && break

		if [[ "${choice}" =~ ^[0-9]+$ ]] && (( choice > 0 && choice <= total_files )); then
			local selected_file="${files[$((choice - 1))]}"
			local selected_abs
			selected_abs=$(resolve_abs "${source_path}/${selected_file}")

			if [[ "${current_link_abs}" == "${selected_abs}" ]]; then
				printf "      %bAlready active.%b\n" "${CLR_DIM}" "${CLR_RESET}"
				break
			fi

			apply_asset_change "${target_path}" "../${RES_FOLDER}/${selected_file}" "${selected_file}"
			break
		else
			printf "  %bInvalid choice. Enter 1-%d.%b\n" "${CLR_ERROR}" "${total_files}" "${CLR_RESET}"
		fi
	done
}


#######################################
# Main script execution.
#######################################
main() {
	local dirs=()
	shopt -s nullglob
	for d in "${ASSETS_DIR}"/*/; do
		local folder_name="${d%/}"
		folder_name="${folder_name##*/}"
		[[ "${folder_name}" != "overwrite" ]] && dirs+=("${folder_name}")
	done
	shopt -u nullglob

	[[ "${#dirs[@]}" -eq 0 ]] && exit 1
	mapfile -t dirs < <(printf "%s\n" "${dirs[@]}" | sort -V)

	printf "%b==>%b Select base resolution:\n" "${CLR_PRIMARY}" "${CLR_RESET}"
	local i
	for i in "${!dirs[@]}"; do
		local d_name="${dirs[i]}"
		local label="${d_name^}"
		case "${d_name}" in
			"240p")   label="LD (240p)" ;;
			"480p")   label="SD (480p)" ;;
			"576p")   label="PAL (576p)" ;;
			"720p")   label="HD Ready (720p)" ;;
			"1080p")  label="Full HD (1080p)" ;;
			"1440p")  label="WQHD (1440p)" ;;
			"2160p")  label="4K (2160p)" ;;
			"4320p")  label="8K (4320p)" ;;
		esac
		printf "  %2d) %-25s" "$((i + 1))" "${label}"
		if { [[ "${d_name}" == "2160p" ]] && (( SYSTEM_IS_2160P )); } || { [[ "${d_name}" == "default" ]] && ! (( SYSTEM_IS_2160P )); }; then
			printf " %b(current match)%b" "${CLR_DIM}" "${CLR_RESET}"
		fi
		printf "\n"
	done

	local res_choice
	while true; do
		read -rp "Choice [1-${#dirs[@]}, Enter to exit]: " res_choice
		[[ -z "${res_choice}" ]] && exit 0
		if [[ "${res_choice}" =~ ^[0-9]+$ ]] && (( res_choice > 0 && res_choice <= ${#dirs[@]} )); then
			RES_FOLDER="${dirs[$((res_choice - 1))]}"
			break
		else
			printf "  %bInvalid choice. Enter 1-%d.%b\n" "${CLR_ERROR}" "${#dirs[@]}" "${CLR_RESET}"
		fi
	done

	readonly RES_FOLDER
	readonly source_path="${ASSETS_DIR}/${RES_FOLDER}"

	configure_theme_mode

	declare -A seen
	shopt -s nullglob
	for f in "${source_path}"/*.png; do
		local name="${f##*/}"
		local prefix="${name%%_*}"
		seen["${prefix%.png}"]=1
	done
	shopt -u nullglob

	local sorted_prefixes
	mapfile -t sorted_prefixes < <(printf "%s\n" "${!seen[@]}" | sort)

	for p in "${sorted_prefixes[@]}"; do
		configure_asset "${p}"
	done

	if (( CHANGES_MADE )); then
		# Check if the configured theme is actually the active one
		local active_theme
		active_theme=$(plymouth-set-default-theme)

		if [[ "${active_theme}" != "${THEME_NAME}" ]]; then
			printf "\n%bNote:%b Theme '%s' is configured but not active (Current: %s).\n" "${CLR_WARNING}" "${CLR_RESET}" "${THEME_NAME}" "${active_theme}"
			printf "Do you want to set '%s' as default and rebuild? (y/N): " "${THEME_NAME}"
		else
			printf "\n%b==>%b Rebuild initramfs for '%s'? (y/N): " "${CLR_PRIMARY}" "${CLR_RESET}" "${THEME_NAME}"
		fi

		local update_choice
		read -rp "" update_choice
		if [[ "${update_choice}" =~ ^[Yy]$ ]]; then
			printf "%bUpdating initramfs...%b\n" "${CLR_ACTION}" "${CLR_RESET}"
			# This command sets the theme AND triggers the rebuild
			plymouth-set-default-theme -R "${THEME_NAME}"
			printf "%bSuccess.%b\n" "${CLR_SUCCESS}" "${CLR_RESET}"
		fi
	else
		printf "\n%b==>%b No changes made.%b\n" "${CLR_DIM}" "${CLR_RESET}" "${CLR_RESET}"
	fi
}

main "$@"


# vim: ts=4 sw=4 noet:
# kate: space-indent off; indent-width 4; mixed-indent off;

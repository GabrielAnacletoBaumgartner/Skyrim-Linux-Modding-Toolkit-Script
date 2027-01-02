#!/usr/bin/env bash
# shellcheck disable=SC2194
# The check above is disable due to many false postivies in my VsCode.
# Skyrim Modding Toolkit Scripts for Linux
# More info on GitHub page: "Future Link"

set -Eeuo pipefail
umask 022

# --- Settings ---

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/skyrim-modding-toolkit-scripts"

SKYRIM_DIR=""
FLUORINE_DIR=""
INSTANCE_DIR=""
GIT_DIR=""
JOBS=$(nproc)
TOOL_BODYSLIDE=yes
TOOL_RESAVER=yes
TOOL_NIFSKOPE=yes
TOOL_PANDORA=yes
TOOL_CATHEDRAL=yes
BACKUP_MODS=yes

PATH_SETTINGS=(SKYRIM_DIR FLUORINE_DIR INSTANCE_DIR GIT_DIR)
SETTINGS=("${PATH_SETTINGS[@]}" TOOL_BODYSLIDE TOOL_RESAVER TOOL_NIFSKOPE TOOL_PANDORA TOOL_CATHEDRAL BACKUP_MODS)

# --- Tool sources ---

BS_REPO_URL='https://github.com/ousnius/BodySlide-and-Outfit-Studio.git'
RS_REPO_URL='https://github.com/mdfairch/FallrimTools.git'
NS_REPO_URL='https://github.com/fo76utils/nifskope.git'
PD_REPO_URL='https://github.com/Monitor221hz/Pandora-Behaviour-Engine-Plus.git'
CO_REPO_URL='https://github.com/Guekka/cathedral-assets-optimizer.git'

# --- Menus ---

main_menu() {
    local choice

    load_settings
    save_settings

    while true; do
        clear_screen
        printf '\n==> Skyrim Modding Toolkit Scripts for Linux\n'
        printf '1. Variables and Paths\n'
		printf '2. Select Native Tools\n'
		printf '3. prepare dependencies - TESTS\n'
        printf '4. Backup Mods (%s)\n' "$BACKUP_MODS"
        printf '5. Start\n'
        printf '0. Clean uninstall script\n'
        printf 'Choice: '
        IFS= read -r choice || return 0

        case "$choice" in
            1) paths_menu ;;
            2) tools_menu ;;
            3) prepare_dependencies ;;
            4) toggle_setting BACKUP_MODS ;;
            5) clear_screen; start_build; pause_screen ;;
            0) clean_uninstall ;;
            *) printf 'Invalid choice.\n'; pause_screen ;;
        esac
    done
}

paths_menu() {
    local choice

    while true; do
        clear_screen
        printf '\n==> Variables and Paths\n'
        printf '1. Skyrim directory:      %s\n' "$SKYRIM_DIR"
        printf '2. Fluorine directory:    %s\n' "$FLUORINE_DIR"
        printf '3. Instance directory:    %s\n' "$INSTANCE_DIR"
        printf '4. Git directory:         %s\n' "$GIT_DIR"
        printf '0. Back\n'

		printf '\n==> Legend\n'
		printf '1. Skyrim directory: Game installation folder.\n'
		printf '2. Fluorine directory: Mod manager installation folder.\n'
		printf '3. Instance directory: Instance folder of your mod manager containing mods and profiles. Used for auto installing the mods after compilation.\n'
		printf '4. Git directory: Folder for source repositories, backups and build logs.\n'


        printf '\nChoice: '
        IFS= read -r choice || return 0

        case "$choice" in
            1) edit_path SKYRIM_DIR 'Skyrim directory' ;;
            2) edit_path FLUORINE_DIR 'Fluorine directory' ;;
            3) edit_path INSTANCE_DIR 'instance directory' ;;
            4) edit_path GIT_DIR 'Git directory' ;;
            0) return ;;
            *) printf 'Invalid choice.\n'; pause_screen ;;
        esac
    done
}

prepare_dependencies() {
    local -a dlist=()

    # Merge dependencies from selected tools.
    case yes in
        "$TOOL_BODYSLIDE")
             dlist+=(base-devel git git-lfs cmake ninja pkgconf wxwidgets-gtk3 wxwidgets-common libglvnd glu glew directx-headers bullet openexr imath catch2 libxml2 zlib curl tar);;&
        "$TOOL_RESAVER")
            dlist+=(git maven jdk17-openjdk gtk3);;&
        "$TOOL_NIFSKOPE")
            dlist+=(base-devel git qt6-base qt6-imageformats qt6-tools libglvnd glu);;&
        "$TOOL_PANDORA")
            dlist+=(git dotnet-sdk-10.0);;&
        "$TOOL_CATHEDRAL")
            dlist+=(base-devel git cmake ninja pkgconf curl zip unzip tar qt6-base qt6-tools onetbb rust);;
    esac

    if (( ${#dlist[@]} == 0 )); then
        printf 'No tools selected.\n'
        pause_screen
        return 0
    fi

    # Sort alphabetically and remove duplicate dependencies.
    mapfile -t dlist < <(printf '%s\n' "${dlist[@]}" | LC_ALL=C sort -u)

    printf '\n==> Dependencies to Install:\n'
    printf '%s\n' "${dlist[@]}"
    sudo pacman -S --needed "${dlist[@]}"
}

tools_menu() {
    local choice bs_mark rs_mark ns_mark pd_mark co_mark

    while true; do
        clear_screen
        bs_mark=' '
        rs_mark=' '
        ns_mark=' '
        pd_mark=' '
        co_mark=' '
        [[ "$TOOL_BODYSLIDE" == yes ]] && bs_mark=x
        [[ "$TOOL_RESAVER" == yes ]] && rs_mark=x
        [[ "$TOOL_NIFSKOPE" == yes ]] && ns_mark=x
        [[ "$TOOL_PANDORA" == yes ]] && pd_mark=x
        [[ "$TOOL_CATHEDRAL" == yes ]] && co_mark=x

        printf '\n==> Select Tools\n'
        printf '1. [%s] BodySlide and Outfit Studio\n' "$bs_mark"
        printf '2. [%s] ReSaver\n' "$rs_mark"
        printf '3. [%s] NifSkope\n' "$ns_mark"
        printf '4. [%s] Pandora Behaviour Engine+\n' "$pd_mark"
        printf '5. [%s] Cathedral Assets Optimizer\n' "$co_mark"
        printf '0. Back\nChoice: '
        IFS= read -r choice || return 0

        case "$choice" in
            1) toggle_setting TOOL_BODYSLIDE ;;
            2) toggle_setting TOOL_RESAVER ;;
            3) toggle_setting TOOL_NIFSKOPE ;;
            4) toggle_setting TOOL_PANDORA ;;
            5) toggle_setting TOOL_CATHEDRAL ;;
            0) return ;;
            *) printf 'Invalid choice.\n'; pause_screen ;;
        esac
    done
}

# --- Build process and cleanup ---

start_build() {
    local answer
    local game_real instance git_root
    local -a repos=()

    if [[ "$TOOL_BODYSLIDE" != yes && "$TOOL_RESAVER" != yes && "$TOOL_NIFSKOPE" != yes && "$TOOL_PANDORA" != yes && "$TOOL_CATHEDRAL" != yes ]]; then
        printf 'No tools selected.\n'
        return
    fi

    if ! check_required_paths; then
        printf 'Complete Variables and Paths before building.\n'
        return 0
    fi

    printf '\n==> Build plan\n'

    case yes in
        "$TOOL_BODYSLIDE")
             printf 'Tool: BodySlide and Outfit Studio\n';;&
        "$TOOL_RESAVER")
            printf 'Tool: ReSaver\n';;&
        "$TOOL_NIFSKOPE")
            printf 'Tool: NifSkope\n';;&
        "$TOOL_PANDORA")
            printf 'Tool: Pandora Behaviour Engine+\n';;&
        "$TOOL_CATHEDRAL")
            printf 'Tool: Cathedral Assets Optimizer\n';;
    esac
    printf 'Backup Mods: %s\n' "$BACKUP_MODS"
    printf 'Git: %s\nMods: %s\n' "$GIT_DIR" "${INSTANCE_DIR%/}/mods"

    printf '\nNew source repositories will be removed after installation.\n'

    if [[ "$BACKUP_MODS" == no ]]; then
        printf '\nWARNING: Backup Mods is disabled.\n'
        printf 'The following mods will be deleted if they exist, without a backup:\n'
        case yes in
            "$TOOL_BODYSLIDE")
                printf ' - BodySlide and Outfit Studio - Linux\n';;&
            "$TOOL_RESAVER")
                printf ' - ReSaver - Linux\n';;&
            "$TOOL_NIFSKOPE")
                printf ' - NifSkope - Linux\n';;&
            "$TOOL_PANDORA")
                printf ' - Pandora Behaviour Engine+ - Linux\n';;&
            "$TOOL_CATHEDRAL")
                printf ' - Cathedral Assets Optmizer - Linux\n';;
        esac
    else
        printf '\nExisting installed mods are backed up before replacement.\n'
    fi

    printf 'Start build? [y/N]: '
    IFS= read -r answer || return 0
    [[ "$answer" == y || "$answer" == Y || "$answer" == yes ]] || return 0

    prepare_paths game_real instance git_root

    case yes in
        "$TOOL_BODYSLIDE")
            repos+=("$git_root/BodySlide-and-Outfit-Studio");;&
        "$TOOL_RESAVER")
            repos+=("$git_root/FallrimTools");;&
        "$TOOL_NIFSKOPE")
            repos+=("$git_root/nifskope");;&
        "$TOOL_PANDORA")
            repos+=("$git_root/Pandora-Behaviour-Engine-Plus");;&
        "$TOOL_CATHEDRAL")
            repos+=("$git_root/cathedral-assets-optimizer");;
    esac

    if ! resolve_source_conflicts "$git_root" "$instance" "$game_real" "${repos[@]}"; then
        printf 'Build cancelled.\n'
        return 0
    fi

    prepare_dependencies

    case yes in
        "$TOOL_BODYSLIDE")
            step 'BodySlide and Outfit Studio'
            build_bodyslide "$git_root" "$instance" "$game_real" "$SKYRIM_DIR"
            remove_source "$git_root/BodySlide-and-Outfit-Studio" "$BS_REPO_URL" "$git_root" "$instance" "$game_real";;&
        "$TOOL_RESAVER")
            step 'ReSaver'
            build_resaver "$git_root" "$instance" "$game_real"
            remove_source "$git_root/FallrimTools" "$RS_REPO_URL" "$git_root" "$instance" "$game_real";;&
        "$TOOL_NIFSKOPE")
            step 'NifSkope'
            build_nifskope "$git_root" "$instance" "$game_real" "$SKYRIM_DIR"
            remove_source "$git_root/nifskope" "$NS_REPO_URL" "$git_root" "$instance" "$game_real";;&
        "$TOOL_PANDORA")
            step 'Pandora Behaviour Engine+'
            build_pandora "$git_root" "$instance" "$game_real"
            remove_source "$git_root/Pandora-Behaviour-Engine-Plus" "$PD_REPO_URL" "$git_root" "$instance" "$game_real";;&
        "$TOOL_CATHEDRAL")
            step 'Cathedral Assets Optimizer'
            build_cathedral "$git_root" "$instance" "$game_real"
            remove_source "$git_root/cathedral-assets-optimizer" "$CO_REPO_URL" "$git_root" "$instance" "$game_real"
    esac

    printf '\nAll selected tools are ready.\n'
    printf 'No files were installed in the real Skyrim Data directory.\n'

    printf '\n###########\n'
    printf '# WARNING #\n'
    printf '###########\n\n'
    printf 'Enable the newly installed mods in Fluorine and disable conflicting old versions.\n'
    printf 'Add the tools as native Linux executables, without Proton.\n\n'

    printf 'BodySlide and Outfit Studio:\n'
    printf 'Add both executables from CalienteTools/BodySlide.\n'
    printf 'Set their working folder to CalienteTools/BodySlide inside the mod.\n\n'

    printf 'ReSaver:\n'
    printf 'Follow AddToExecutables.txt inside the ReSaver - Linux mod.\n'
    printf 'Set the Skyrim and save directories in ReSaver if needed.\n\n'

    printf 'NifSkope:\n'
    printf 'Add NifSkope from the mod folder and use that folder as its working directory.\n'
    printf 'Set QT_QPA_PLATFORM=xcb in Wrapper Options if using Wayland.\n'
    printf 'Textures may be missing until you go to Options -> Settings...\n'
    printf 'Then go to Resources -> Paths -> Skyrim SE -> Auto Detect Game Paths.\n'
    printf 'Save the settings and you are good to go.\n\n'

    printf 'Pandora Behaviour Engine+:\n'
    printf 'Add Pandora Behaviour Engine+ from the mod folder and use that folder as its working directory.\n'
    printf 'Automatic game detection is disabled on Linux. Set the following in Arguments:\n'
    printf ' --tesv:"%s"\n' "${SKYRIM_DIR%/}"
    printf 'Use a separate output mod for generated behaviors.\n'
}

clean_uninstall() {
    local answer script_path

    clear_screen
    script_path=$(realpath -e -- "${BASH_SOURCE[0]}")
    [[ -f "$script_path" ]] || die 'Could not locate the running script.'
    [[ "$CONFIG_DIR" == /*/skyrim-modding-toolkit-scripts && ! -L "$CONFIG_DIR" ]] ||
        die "Unsafe config directory: $CONFIG_DIR"

    printf '\n==> Clean uninstall script\n'
    printf 'The following will be permanently removed:\n'
    printf 'Script: %s\nSettings directory: %s\n' "$script_path" "$CONFIG_DIR"
    printf 'Installed mods, Git repositories, backups and build logs will not be removed.\n'
    printf 'Type UNINSTALL to confirm, or press Enter to cancel: '
    IFS= read -r answer || return 0
    if [[ "$answer" != UNINSTALL ]]; then
        printf 'Uninstall cancelled.\n'
        pause_screen
        return 0
    fi

    # Delete settings first. If that fails, keep the script for another attempt.
    rm -rf -- "$CONFIG_DIR"
    rm -f -- "$script_path"
    printf '\nUninstall complete.\n'
    exit 0
}

# --- Persistent settings ---

load_settings() {
    local line key value allowed

    [[ "$CONFIG_DIR" == /* ]] || die 'The config directory must be an absolute path.'
    [[ ! -L "$CONFIG_DIR" ]] || die "Refusing to use a linked config directory: $CONFIG_DIR"
    [[ ! -e "$CONFIG_DIR" || -d "$CONFIG_DIR" ]] || die "Invalid config directory: $CONFIG_DIR"

    # Read known keys without executing the configuration.
    [[ -f "$CONFIG_DIR/settings.conf" ]] || return 0

    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ "$line" == *=* && "$line" != \#* ]] || continue
        key=${line%%=*}
        value=${line#*=}
        for allowed in "${SETTINGS[@]}"; do
            if [[ "$key" == "$allowed" ]]; then
                printf -v "$key" '%s' "$value"
                break
            fi
        done
    done < "$CONFIG_DIR/settings.conf"

    for key in TOOL_BODYSLIDE TOOL_RESAVER TOOL_NIFSKOPE TOOL_PANDORA TOOL_CATHEDRAL; do
        [[ "${!key}" == yes || "${!key}" == no ]] || printf -v "$key" '%s' no
    done
    [[ "$BACKUP_MODS" == yes || "$BACKUP_MODS" == no ]] || BACKUP_MODS=yes
}

# Write settings atomically.
save_settings() {
    local tmp key

    mkdir -p -- "$CONFIG_DIR"
    tmp=$(mktemp "$CONFIG_DIR/.settings.XXXXXX")
    {
        printf '# Skyrim Modding Toolkit Scripts for Linux settings. One value per line.\n'
        for key in "${SETTINGS[@]}"; do
            printf '%s=%s\n' "$key" "${!key}"
        done
    } > "$tmp"

    chmod 600 "$tmp"
    mv -T -- "$tmp" "$CONFIG_DIR/settings.conf"
}

edit_path() {
    local key=$1 label=$2
    local value

    printf 'Enter %s (blank keeps current, clear removes it): ' "$label"
    IFS= read -r value || return 0
    [[ -n "$value" ]] || return 0

    if [[ "$value" == clear ]]; then
        printf -v "$key" '%s' ''
    else
        case "$value" in
            '~') value=$HOME ;;
            '~/'*) value="$HOME/${value:2}" ;;
        esac
        if [[ "$value" != /* ]]; then
            printf 'Use an absolute path or a path starting with ~/.\n'
            pause_screen
            return 0
        fi
        printf -v "$key" '%s' "$value"
    fi

    save_settings
}

toggle_setting() {
    local key=$1

    if [[ "${!key}" == yes ]]; then
        printf -v "$key" '%s' no
    else
        printf -v "$key" '%s' yes
    fi

    save_settings
}

# --- Path validation ---

prepare_paths() {
    # Return the validated paths to the caller.
    local -n game_real_out=$1 instance_out=$2 git_root_out=$3
    local mods p

    check_required_paths || die 'Complete Variables and Paths before building.'
    [[ $EUID -ne 0 ]] || die 'Run as your normal user, not with sudo.'
    command -v pacman >/dev/null || die 'This builder requires Arch Linux.'

    [[ -d "$SKYRIM_DIR" ]] || die "Skyrim directory not found: $SKYRIM_DIR"
    game_real_out=$(realpath -e -- "$SKYRIM_DIR")
    [[ -n "$(find "$game_real_out" -maxdepth 1 -iname skyrimse.exe -type f -print -quit)" ]] ||
        die "SkyrimSE.exe not found in $game_real_out"
    [[ -d "$FLUORINE_DIR" ]] || die "Fluorine directory not found: $FLUORINE_DIR"

    instance_out=$(realpath -m -- "$INSTANCE_DIR")
    mods="$instance_out/mods"
    git_root_out=$(realpath -m -- "$GIT_DIR")

    [[ -d "$instance_out" ]] || die "Instance not found: $instance_out"
    [[ -d "$mods" ]] || die "Mods directory not found: $mods"

    for p in "$mods" "$git_root_out"; do
        safe_write_path "$p" "$game_real_out"
        [[ "$p" != "$HOME" ]] || die "Choose a dedicated directory instead of $HOME"
    done

    [[ "$git_root_out" != "$mods" && "$git_root_out" != "$mods/"* ]] ||
        die "Working directory is inside mods: $git_root_out"

    [[ -w "$mods" && -w "$instance_out" ]] || die 'The mods or instance directory is not writable.'
    mkdir -p -- "$git_root_out"
}

check_required_paths() {
    local key missing=no

    for key in "${PATH_SETTINGS[@]}"; do
        if [[ "${!key}" != /* ]]; then
            printf 'Set an absolute path for %s.\n' "$key"
            missing=yes
        fi
    done

    [[ "$missing" == no ]]
}

# Never write build files into the real game directory.
safe_write_path() {
    local path=$1 game_real=$2
    local resolved

    [[ "$path" == /* ]] || die "Not an absolute path: $path"
    resolved=$(realpath -m -- "$path")
    [[ "$resolved" == "$path" ]] || die "Unsafe or linked output path: $path"
    [[ "$resolved" != / && "$resolved" != "$game_real" && "$resolved" != "$game_real/"* ]] ||
        die "Refusing to write inside the game directory: $path"
}

# --- Source and installation helpers ---

# Ask about every conflicting source before moving or removing any of them.
resolve_source_conflicts() {
    local git_root=$1 instance=$2 game_real=$3
    shift 3

    local repo choice backup i
    local -a repos=("$@") actions=()

    for repo in "${repos[@]}"; do
        check_source_path "$repo" "$git_root" "$instance" "$game_real"

        if [[ ! -e "$repo" && ! -L "$repo" ]]; then
            actions+=(skip)
            continue
        fi

        [[ -d "$repo" && ! -L "$repo" ]] || die "Invalid source directory: $repo"

        printf '\nWARNING: A directory already exists: %s\n' "$repo"
        printf 'It may contain another project or local changes.\n'
        printf '1. Remove permanently\n2. Back up the entire directory\n0. Cancel build\n'

        while true; do
            printf 'Choice: '
            IFS= read -r choice || return 1

            case "$choice" in
                1) actions+=(remove); break ;;
                2)
                    backup="$repo - backup"
                    [[ ! -e "$backup" && ! -L "$backup" ]] || die "Backup already exists: $backup"
                    actions+=(backup)
                    break
                    ;;
                0|'') return 1 ;;
                *) printf 'Invalid choice.\n' ;;
            esac
        done
    done

    for i in "${!repos[@]}"; do
        repo=${repos[i]}
        case "${actions[i]}" in
            remove)
                check_source_path "$repo" "$git_root" "$instance" "$game_real"
                printf 'Removing existing source: %s\n' "$repo"
                rm -rf -- "$repo" || die "Could not remove $repo"
                ;;
            backup)
                check_source_path "$repo" "$git_root" "$instance" "$game_real"
                backup="$repo - backup"
                safe_write_path "$backup" "$game_real"
                [[ ! -e "$backup" && ! -L "$backup" ]] || die "Backup already exists: $backup"
                mv -T -n -- "$repo" "$backup" || die "Could not back up $repo"
                [[ ! -e "$repo" ]] || die "Could not back up $repo"
                printf 'Previous source backed up to %s\n' "$backup"
                ;;
        esac
    done

    return 0
}

clone_source() {
    local repo=$1 url=$2 git_root=$3 instance=$4 game_real=$5
    shift 5

    check_source_path "$repo" "$git_root" "$instance" "$game_real"
    [[ ! -e "$repo" && ! -L "$repo" ]] || die "Source directory already exists: $repo"
    git clone "$@" "$url" "$repo"
}

remove_source() {
    local repo=$1 url=$2 git_root=$3 instance=$4 game_real=$5
    local origin

    check_source_path "$repo" "$git_root" "$instance" "$game_real"
    [[ -d "$repo/.git" && ! -L "$repo/.git" ]] || die "Not a Git clone: $repo"
    origin=$(git -C "$repo" remote get-url origin) || die "Missing Git origin: $repo"
    [[ "${origin%.git}" == "${url%.git}" ]] || die "Unexpected Git origin in $repo: $origin"

    printf 'Removing source: %s\n' "$repo"
    rm -rf -- "$repo"
}

# Replace existing mods according to the backup setting.
publish_directory() {
    local staging=$1 target=$2 git_root=$3 mods=$4 game_real=$5 backup_mods=$6
    local backup=""

    safe_write_path "$staging" "$game_real"
    safe_write_path "$target" "$game_real"
    [[ -d "$staging" && ! -L "$staging" ]] || die "Invalid staging directory: $staging"
    [[ "$(dirname -- "$target")" == "$mods" ]] || die "Invalid mod directory: $target"

    if [[ -e "$target" || -L "$target" ]]; then
        [[ -d "$target" && ! -L "$target" ]] || die "Invalid destination: $target"

        if [[ "$backup_mods" == no ]]; then
            printf 'Removing previous mod: %s\n' "$target"
            rm -rf -- "$target"
        else
            backup="$git_root/$(basename -- "$target") - backup"
            safe_write_path "$backup" "$game_real"
            [[ ! -e "$backup" && ! -L "$backup" ]] || die "Backup already exists: $backup"
            if ! mv -T -n -- "$target" "$backup" || [[ -e "$target" ]]; then
                die "Could not back up $target"
            fi
            printf 'Previous version backed up to %s\n' "$backup"
        fi
    fi

    if ! mv -T -- "$staging" "$target"; then
        if [[ -n "$backup" && ! -e "$target" ]]; then
            mv -T -- "$backup" "$target" || true
        fi
        die "Could not publish $target"
    fi
}

check_source_path() {
    local repo=$1 git_root=$2 instance=$3 game_real=$4
    local mods="$instance/mods"
    local protected

    safe_write_path "$repo" "$game_real"
    [[ "$(dirname "$repo")" == "$git_root" ]] || die "Invalid source directory: $repo"

    for protected in "$game_real" "$instance" "$mods" \
                     "$(realpath -m -- "$FLUORINE_DIR")" "$(realpath -m -- "$CONFIG_DIR")" \
                     "$(realpath -m -- "${BASH_SOURCE[0]}")"; do
        [[ "$protected" != "$repo" && "$protected" != "$repo/"* ]] ||
            die "Source directory contains a persistent path: $protected"
    done
}

# --- BodySlide and Outfit Studio ---

# https://github.com/ousnius/BodySlide-and-Outfit-Studio/wiki/Building-on-Linux
# https://github.com/ousnius/BodySlide-and-Outfit-Studio/wiki/Installation-on-Linux
build_bodyslide() {
    local git_root=$1 instance=$2 game_real=$3 skyrim_dir=$4
    local mods="$instance/mods"

    local REPO="$git_root/BodySlide-and-Outfit-Studio"
    local BUILD="$REPO/build/native-builder"
    local PACKAGE="$REPO/BodySlide and Outfit Studio" DEST="$mods/BodySlide and Outfit Studio - Linux"
    local LOG_ROOT="$git_root/native-builder-logs/BodySlide"
    local STAGING BS exe xml dir feature pattern label commit install_stage p data_path replacement

    check_source_path "$REPO" "$git_root" "$instance" "$game_real"

    for p in "$REPO" "$BUILD" "$PACKAGE" "$DEST" "$LOG_ROOT"; do
        safe_write_path "$p" "$game_real"
    done

    [[ "$mods" != "$REPO" && "$mods" != "$REPO/"* ]] ||
        die "The mods directory must be outside the source repository."

    mkdir -p -- "$LOG_ROOT"
    LOG_ROOT=$(mktemp -d "$LOG_ROOT/run.XXXXXX")

    step '1/7 - Official source, submodules and Git LFS'
    git lfs install
    clone_source "$REPO" "$BS_REPO_URL" "$git_root" "$instance" "$game_real" --recursive
    git -C "$REPO" submodule update --init --recursive
    git -C "$REPO" lfs pull
    git -C "$REPO" lfs fsck
    commit=$(git -C "$REPO" rev-parse HEAD)
    printf 'Source revision: %s\n' "$commit"

    mkdir -p -- "$BUILD"
    [[ -z "$(find "$BUILD" -mindepth 1 -maxdepth 1 -print -quit)" ]] ||
        die "Build directory is not empty: $BUILD"

    step '2/7 - Outfit Studio FBX SDK'
    local SDK_ROOT="$REPO/dependencies/fbxsdk"
    local SDK_URL='https://damassets.autodesk.net/content/dam/autodesk/www/files/fbx202037_fbxsdk_gcc_linux.tar.gz'
    local SDK_ARCHIVE="$REPO/fbx202037_fbxsdk_gcc_linux.tar.gz"
    local SDK_TMP="" INSTALLER="" FBX_RELEASE="" FBX_DEBUG="" libdir

    for p in "$SDK_ROOT" "$SDK_ARCHIVE" "$SDK_ARCHIVE.part"; do
        safe_write_path "$p" "$game_real"
    done

    if [[ ! -f "$SDK_ROOT/include/fbxsdk.h" ]]; then
        if [[ ! -f "$SDK_ARCHIVE" ]]; then
            curl --fail --location --retry 3 --output "$SDK_ARCHIVE.part" "$SDK_URL" ||
                die 'FBX SDK download failed. Use the official Autodesk C++ Linux SDK.'
            mv -- "$SDK_ARCHIVE.part" "$SDK_ARCHIVE"
        fi
        SDK_TMP=$(mktemp -d "$REPO/.fbxsdk-installer.XXXXXX")
        tar -xzf "$SDK_ARCHIVE" -C "$SDK_TMP"
        INSTALLER=$(find "$SDK_TMP" -type f -name fbx202037_fbxsdk_linux -print -quit)
        [[ -n "$INSTALLER" ]] || die 'FBX SDK installer not found in the archive.'
        chmod u+x "$INSTALLER"
        mkdir -p -- "$SDK_ROOT"
        printf 'Read and accept the Autodesk license if you agree.\n'
        (cd "$(dirname "$INSTALLER")" && "$INSTALLER" "$SDK_ROOT")
        rm -rf -- "$SDK_TMP"
    fi

    [[ -f "$SDK_ROOT/include/fbxsdk.h" ]] || die "FBX SDK not installed at $SDK_ROOT"
    # Detect the available SDK library layout.
    for libdir in "$SDK_ROOT/lib" "$SDK_ROOT/lib/gcc/x64" "$SDK_ROOT/lib/gcc/x86_64"; do
        if [[ -f "$libdir/release/libfbxsdk.a" && -f "$libdir/debug/libfbxsdk.a" ]]; then
            FBX_RELEASE="$libdir/release/libfbxsdk.a"
            FBX_DEBUG="$libdir/debug/libfbxsdk.a"
            break
        fi
    done
    [[ -n "$FBX_RELEASE" && -n "$FBX_DEBUG" ]] || die 'Static FBX release/debug libraries not found.'
    printf 'FBX release: %s\nFBX debug: %s\n' "$FBX_RELEASE" "$FBX_DEBUG"

    step '3/7 - Local fixes and CMake configuration'
    patch_bodyslide "$SDK_ROOT" "$REPO" "$game_real"
    cmake -S "$REPO" -B "$BUILD" -G Ninja \
        -DCMAKE_BUILD_TYPE=RelWithDebInfo \
        -DCMAKE_C_COMPILER=/usr/bin/gcc \
        -DCMAKE_CXX_COMPILER=/usr/bin/g++ \
        -DBSOS_BUILD_TESTS=ON \
        -DBSOS_ENABLE_FBXSDK=ON \
        -DBSOS_FBXSDK_ROOT="$SDK_ROOT" \
        -DFBXSDK_INCLUDE_DIR="$SDK_ROOT/include" \
        -DFBXSDK_LIBRARY_RELEASE="$FBX_RELEASE" \
        -DFBXSDK_LIBRARY_DEBUG="$FBX_DEBUG" \
        -DBSOS_ENABLE_BULLET=ON \
        -DBSOS_ENABLE_OPENEXR=ON 2>&1 | tee "$LOG_ROOT/configure.log"

    # Stop if CMake silently disables one of the requested optional features.
    ninja -C "$BUILD" -t commands OutfitStudio > "$LOG_ROOT/outfitstudio-commands.log"
    for feature in 'FBX:libfbxsdk|[-]lfbxsdk' \
                   'Bullet:libBulletDynamics|[-]lBulletDynamics' \
                   'OpenEXR:libOpenEXRCore|[-]lOpenEXRCore'; do
        label="${feature%%:*}"
        pattern="${feature#*:}"
        grep -Eiq -- "$pattern" "$LOG_ROOT/outfitstudio-commands.log" ||
            die "$label not found in the OutfitStudio link commands. See $LOG_ROOT."
    done

    step "4/7 - Native build ($JOBS parallel jobs)"
    cmake --build "$BUILD" --target BodySlide OutfitStudio BSOSTests \
        --parallel "$JOBS" 2>&1 | tee "$LOG_ROOT/build.log"

    step '5/7 - Official tests'
    ctest --test-dir "$BUILD" --output-on-failure --no-tests=error \
        2>&1 | tee "$LOG_ROOT/tests.log"

    step '6/7 - Create the Fluorine mod package'
    STAGING=$(mktemp -d "$REPO/.native-package.XXXXXX")
    BS="$STAGING/CalienteTools/BodySlide"
    mkdir -p -- "$BS"
    install -m 755 "$BUILD/BodySlide" "$BUILD/OutfitStudio" "$BS/"
    cp -a -- "$REPO/res" "$REPO/lang" "$BS/"

    for xml in BodySlide.xml BuildSelection.xml Config.xml OutfitStudio.xml RefTemplates.xml; do
        cp -- "$REPO/$xml" "$BS/"
    done

    # Set the Skyrim Data path in the packaged configuration.
    data_path=$(printf '%s' "${skyrim_dir%/}/Data/" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g')
    replacement=$(printf '%s' "$data_path" | sed 's/[\\&@]/\\&/g')
    safe_write_path "$BS/Config.xml" "$game_real"
    sed -i -E \
        -e "/<GameDataPaths>/,/<\/GameDataPaths>/s@<SkyrimSpecialEdition>[^<]*</SkyrimSpecialEdition>|<SkyrimSpecialEdition[[:space:]]*/>@<SkyrimSpecialEdition>$replacement</SkyrimSpecialEdition>@" \
        -e "s@<GameDataPath>[^<]*</GameDataPath>|<GameDataPath[[:space:]]*/>@<GameDataPath>$replacement</GameDataPath>@" \
        "$BS/Config.xml"

    [[ "$(sed -n '/<GameDataPaths>/,/<\/GameDataPaths>/p' "$BS/Config.xml")" == *"<SkyrimSpecialEdition>$data_path</SkyrimSpecialEdition>"* ]] &&
        grep -Fq "<GameDataPath>$data_path</GameDataPath>" "$BS/Config.xml" ||
        die 'Could not set the Skyrim Data path in Config.xml.'
    printf 'Configured Skyrim Data path: %s\n' "${skyrim_dir%/}/Data/"

    for dir in SliderSets Automations PoseData RefTemplates ShapeData SliderCategories SliderGroups SliderPresets; do
        mkdir -p -- "$BS/$dir"
    done

    for exe in BodySlide OutfitStudio; do
        LC_ALL=C ldd "$BS/$exe" | tee "$LOG_ROOT/ldd-$exe.log"
        if grep -q 'not found' "$LOG_ROOT/ldd-$exe.log"; then
            die "Missing shared library in $exe; package not installed."
        fi
    done

    [[ ! -e "$PACKAGE" && ! -L "$PACKAGE" ]] || die "Package directory already exists: $PACKAGE"
    mv -T -- "$STAGING" "$PACKAGE"

    step '7/7 - Install the package into Fluorine'
    install_stage=$(mktemp -d "$mods/.native-install.XXXXXX")
    cp -a -- "$PACKAGE/." "$install_stage/"
    publish_directory "$install_stage" "$DEST" "$git_root" "$mods" "$game_real" "$BACKUP_MODS"

    clear_screen
    printf '\nBUILD COMPLETE.\n'
    printf 'Source:  %s\nPackage: %s\nMod:     %s\nLogs:    %s\n' "$REPO" "$PACKAGE" "$DEST" "$LOG_ROOT"
    printf 'Enable the new mod in Fluorine and disable conflicting old versions.\n'
    printf 'No files were installed in the real Skyrim Data directory.\n'
}

patch_bodyslide() {
    local sdk=$1 repo=$2 game_real=$3
    local header="$sdk/include/fbxsdk/core/base/fbxredblacktree.h"
    local app="$repo/src/ui/AppSetup.cpp"
    local body p

    for p in "$header" "$app"; do
        safe_write_path "$p" "$game_real"
        safe_write_path "$p.pre-linux-build.bak" "$game_real"
        [[ -f "$p" ]] || die "Patch target not found: $p"
    done

    # Fix the FBX SDK typo before compiling.
    if grep -Fq 'while (lParent && lParent->mLefttChild == lNode)' "$header"; then
        [[ -f "$header.pre-linux-build.bak" ]] || cp -p -- "$header" "$header.pre-linux-build.bak"
        sed -i 's/while (lParent \&\& lParent->mLefttChild == lNode)/while (lParent \&\& lParent->mLeftChild == lNode)/g' "$header"
        printf 'Patched: fbxredblacktree.h\n'
    else
        printf 'No known FBX SDK typo found.\n'
    fi
    if grep -Fq 'mLefttChild' "$header"; then
        die "Unexpected FBX SDK typo in $header"
    fi

    # Check the locale function before replacing it.
    [[ $(grep -c '^void InitLanguage(wxLocale\*& locale)[[:space:]]*{[[:space:]]*$' "$app" || true) == 1 ]] ||
        die "InitLanguage has changed in $app"
    body=$(sed -n '/^void InitLanguage(wxLocale\*& locale)[[:space:]]*{[[:space:]]*$/,/^}[[:space:]]*$/p' "$app")
    [[ "${body##*$'\n'}" =~ ^\}[[:space:]]*$ ]] ||
        die "Could not find the end of InitLanguage in $app"
    if [[ "$body" == *'BSOS_LINUX_ENGLISH_NO_DIALOG'* ]]; then
        printf 'Already patched: AppSetup.cpp\n'
        return 0
    fi
    [[ "$body" == *'wxLocale::IsAvailable(lang)'* && "$body" == *'The system language'* ]] ||
        die "InitLanguage has changed in $app"

    # Use English and suppress locale messages only during initialization.
    [[ -f "$app.pre-linux-build.bak" ]] || cp -p -- "$app" "$app.pre-linux-build.bak"
    sed -i '/^void InitLanguage(wxLocale\*& locale)[[:space:]]*{[[:space:]]*$/,/^}[[:space:]]*$/c\
void InitLanguage(wxLocale*& locale) {\
    // BSOS_LINUX_ENGLISH_NO_DIALOG\
    delete locale;\
    locale = new wxLocale();\
    {\
        wxLogNull suppressLocaleMessages;\
        locale->Init(wxLANGUAGE_ENGLISH_US, 0);\
    }\
}' "$app"
    printf 'Patched: AppSetup.cpp\n'
}

# --- ReSaver ---

build_resaver() {
    local git_root=$1 instance=$2 game_real=$3
    local mods="$instance/mods"

    local repo="$git_root/FallrimTools"
    local dest="$mods/ReSaver - Linux"
    local log_root="$git_root/native-builder-logs/ReSaver"
    local java_home=/usr/lib/jvm/java-17-openjdk
    local stage commit path

    check_source_path "$repo" "$git_root" "$instance" "$game_real"
    for path in "$dest" "$log_root"; do
        safe_write_path "$path" "$game_real"
    done

    mkdir -p -- "$log_root"
    log_root=$(mktemp -d "$log_root/run.XXXXXX")

    step '1/4 - Official ReSaver source'
    clone_source "$repo" "$RS_REPO_URL" "$git_root" "$instance" "$game_real"
    commit=$(git -C "$repo" rev-parse HEAD)
    printf 'Source revision: %s\n' "$commit"

    step '2/4 - Fix case-sensitive Skyrim paths'
    patch_resaver "$repo" "$game_real"

    step '3/4 - Compile ReSaver with Java 17'
    # The upstream tests require save files that are not included in the clone.
    # Copy only runtime libraries, not JUnit and other test dependencies.
    safe_write_path "$repo/target" "$game_real"
    JAVA_HOME="$java_home" PATH="$java_home/bin:$PATH" \
        mvn -f "$repo/pom.xml" clean package -DskipTests -DincludeScope=runtime \
        2>&1 | tee "$log_root/build.log"

    step '4/4 - Install ReSaver into Fluorine'
    [[ -s "$repo/target/ReSaver.jar" && -d "$repo/target/lib" ]] ||
        die "ReSaver build output is incomplete. See $log_root."
    [[ -n "$(find "$repo/target/lib" -maxdepth 1 -type f -name '*.jar' -print -quit)" ]] ||
        die 'No ReSaver runtime libraries found.'

    stage=$(mktemp -d "$mods/.native-install.XXXXXX")
    cp -- "$repo/target/ReSaver.jar" "$stage/"
    mkdir -p -- "$stage/lib"
    cp -- "$repo/target/lib/"*.jar "$stage/lib/"

    {
    printf 'When adding the executable, use the following settings:\n\n'
    printf 'Name: ReSaver\n'
    printf 'Program: %s/bin/java\n' "$java_home"
    printf 'Working folder: %s\n' "$dest"
    printf 'Arguments: -Xms1024m -Xmx8g -jar ReSaver.jar\n'
	} > "$stage/AddToExecutables.txt"

    # Check the packaged application before replacing the installed mod.
    (cd "$stage" && "$java_home/bin/java" -jar ReSaver.jar --help) \
        2>&1 | tee "$log_root/check.log"
    publish_directory "$stage" "$dest" "$git_root" "$mods" "$game_real" "$BACKUP_MODS"

    clear_screen
    printf '\nBUILD COMPLETE.\n'
    printf 'Source: %s\nMod:    %s\nLogs:   %s\n' "$repo" "$dest" "$log_root"
}

patch_resaver() {
    local repo=$1 game_real=$2
    local file

    # Linux file names are case-sensitive.
    for file in "$repo/src/main/java/resaver/Game.java" "$repo/src/main/java/resaver/Mod.java"; do
        safe_write_path "$file" "$game_real"
        [[ -f "$file" ]] || die "Patch target not found: $file"
        grep -Eq 'skyrimse\.exe|SkyrimSE\.exe' "$file" ||
            die "Skyrim executable reference not found in $file"
        sed -i 's/skyrimse\.exe/SkyrimSE.exe/g' "$file"
        printf 'Checked: %s\n' "$(basename "$file")"
    done

    file="$repo/src/main/java/resaver/gui/Scanner.java"
    safe_write_path "$file" "$game_real"
    [[ -f "$file" ]] || die "Patch target not found: $file"
    grep -Eq 'GAME_DIR\.resolve\("[dD]ata"\)' "$file" ||
        die "Skyrim Data directory reference not found in $file"
    sed -i 's/GAME_DIR\.resolve("data")/GAME_DIR.resolve("Data")/g' "$file"
    printf 'Checked: %s\n' "$(basename "$file")"
}

# --- NifSkope ---

build_nifskope() {
    local git_root=$1 instance=$2 game_real=$3 skyrim_dir=$4
    local mods="$instance/mods"

    local repo="$git_root/nifskope"
    local dest="$mods/NifSkope - Linux"
    local log_root="$git_root/native-builder-logs/NifSkope"
    local stage commit path

    check_source_path "$repo" "$git_root" "$instance" "$game_real"
    for path in "$dest" "$log_root"; do
        safe_write_path "$path" "$game_real"
    done

    mkdir -p -- "$log_root"
    log_root=$(mktemp -d "$log_root/run.XXXXXX")

    step '1/3 - NifSkope source and submodules'
    clone_source "$repo" "$NS_REPO_URL" "$git_root" "$instance" "$game_real" --recursive
    commit=$(git -C "$repo" rev-parse HEAD)
    printf 'Source revision: %s\n' "$commit"

    step "2/3 - Native build ($JOBS parallel jobs)"
    (cd "$repo" && /usr/lib/qt6/bin/qmake6 NifSkope.pro) \
        2>&1 | tee "$log_root/configure.log"
    make -C "$repo" -j"$JOBS" 2>&1 | tee "$log_root/build.log"

    step '3/3 - Install NifSkope into Fluorine'
    [[ -x "$repo/release/NifSkope" && -s "$repo/release/nif.xml" && -s "$repo/release/kfm.xml" && -d "$repo/release/shaders" ]] ||
        die "NifSkope build output is incomplete. See $log_root."

    LC_ALL=C ldd "$repo/release/NifSkope" | tee "$log_root/ldd.log"
    if grep -q 'not found' "$log_root/ldd.log"; then
        die 'Missing shared library in NifSkope; package not installed.'
    fi

    # Keep the executable and its resources together.
    stage=$(mktemp -d "$mods/.native-install.XXXXXX")
    cp -a -- "$repo/release/." "$stage/"
    publish_directory "$stage" "$dest" "$git_root" "$mods" "$game_real" "$BACKUP_MODS"
    patch_nifskope_config "$skyrim_dir" "$game_real"

    clear_screen
    printf '\nBUILD COMPLETE.\n'
    printf 'Source: %s\nMod:    %s\nLogs:   %s\n' "$repo" "$dest" "$log_root"
}

patch_nifskope_config() {
    local skyrim_dir=$1 game_real=$2
    local config="${XDG_CONFIG_HOME:-$HOME/.config}/NifTools/NifSkope 2.0.conf"
    local fixed_path key raw map entries="" variant replacement status
    local count offset i key_size type_offset path_size end found=no

    fixed_path=$(convert_nifskope_path "${skyrim_dir%/}") || die 'Could not encode the Skyrim path.'
    key='000000120053006b007900720069006d002000530045'
    safe_write_path "$config" "$game_real"

    # Read the existing Qt map so other game paths are not lost.
    raw=""
    if [[ -f "$config" ]]; then
        raw=$(sed -n '/^\[General\]$/,/^\[/s/^Game%20Paths=//p' "$config")
    fi
    map='0000000800000000'
    if [[ -n "$raw" ]]; then
        raw=${raw#\"}
        raw=${raw%\"}
        [[ "$raw" == '@Variant('*')' ]] || die 'Invalid NifSkope Game Paths value.'
        raw=${raw//\\\"/\\x22}
        map=$(printf '%b' "${raw:9:${#raw}-10}" | od -An -v -tx1 | tr -d ' \n')
    fi
    [[ "$map" =~ ^00000008[0-9a-f]{8}([0-9a-f]{2})*$ ]] || die 'Invalid NifSkope game path map.'

    count=$((16#${map:8:8}))
    offset=16

    # Replace only the Skyrim SE entry in the serialized map.
    for ((i=0; i<count; i++)); do
        (( offset + 8 <= ${#map} )) || die 'Invalid NifSkope game path entry.'
        key_size=$((16#${map:offset:8}))
        type_offset=$((offset + 8 + key_size * 2))
        (( type_offset + 16 <= ${#map} )) || die 'Invalid NifSkope game path entry.'
        [[ "${map:type_offset:8}" == 0000000a ]] || die 'Invalid NifSkope game path type.'
        path_size=$((16#${map:type_offset+8:8}))
        end=$((type_offset + 16 + path_size * 2))
        (( end <= ${#map} )) || die 'Invalid NifSkope game path length.'

        if [[ "${map:offset:type_offset-offset}" == "$key" ]]; then
            entries+="$key"0000000a"$fixed_path"
            found=yes
        else
            entries+=${map:offset:end-offset}
        fi
        offset=$end
    done
    (( offset == ${#map} )) || die 'Invalid NifSkope game path map length.'

    if [[ "$found" == no ]]; then
        entries+="$key"0000000a"$fixed_path"
        count=$((count + 1))
    fi

    printf -v map '00000008%08x%s' "$count" "$entries"
    variant='@Variant('
    for ((i=0; i<${#map}; i+=2)); do
        variant+="\\x${map:i:2}"
    done
    variant+=')'

    mkdir -p -- "$(dirname -- "$config")"

    # Initialize the game manager if NifSkope has never been opened.
    status='@Variant(\0\0\0\b\0\0\0\x1\0\0\0\x12\0S\0k\0y\0r\0i\0m\0 \0S\0\x45\0\0\0\x1\x1)'
    if [[ ! -s "$config" ]] || ! grep -Fxq '[General]' "$config"; then
        printf '\n%s\n' '[General]' 'Game%20Manager%20Version=2' "Game%20Status=$status" "Game%20Paths=$variant" >> "$config"
    else
        replacement=${variant//\\/\\\\}
        if [[ -n "$raw" ]] || grep -Fxq 'Game%20Paths=' "$config"; then
            sed -i "/^\\[General\\]$/,/^\\[/s|^Game%20Paths=.*|Game%20Paths=$replacement|" "$config"
        else
            sed -i "/^\\[General\\]$/a Game%20Paths=$replacement" "$config"
        fi
        if ! grep -q '^Game%20Manager%20Version=' "$config"; then
            sed -i '/^\[General\]$/a Game%20Manager%20Version=2' "$config"
        fi
        if ! grep -q '^Game%20Status=' "$config"; then
            replacement=${status//\\/\\\\}
            sed -i "/^\\[General\\]$/a Game%20Status=$replacement" "$config"
        fi
    fi

    printf 'Configured NifSkope game path: %s\n' "$skyrim_dir"
}

convert_nifskope_path() {
    local path=$1
    local hex

    # Qt stores strings as UTF-16BE with a four-byte length prefix.
    hex=$(printf '%s' "$path" | iconv -f UTF-8 -t UTF-16BE | od -An -v -tx1 | tr -d ' \n') || return 1
    printf '%08x%s' "$((${#hex} / 2))" "$hex"
}

# --- Pandora Behaviour Engine+ ---

build_pandora() {
    local git_root=$1 instance=$2 game_real=$3
    local mods="$instance/mods"

    local repo="$git_root/Pandora-Behaviour-Engine-Plus"
    local dest="$mods/Pandora Behaviour Engine+ - Linux"
    local log_root="$git_root/native-builder-logs/Pandora"
    local stage commit path

    check_source_path "$repo" "$git_root" "$instance" "$game_real"
    for path in "$dest" "$log_root"; do
        safe_write_path "$path" "$game_real"
    done

    mkdir -p -- "$log_root"
    log_root=$(mktemp -d "$log_root/run.XXXXXX")

    step '1/4 - Pandora source and submodules'
    clone_source "$repo" "$PD_REPO_URL" "$git_root" "$instance" "$game_real" --recurse-submodules
    commit=$(git -C "$repo" rev-parse HEAD)
    printf 'Source revision: %s\n' "$commit"

    step '2/4 - Fix Linux game detection and file paths'
    patch_pandora "$repo" "$game_real"

    step '3/4 - Native build with .NET 10'
    (cd "$repo" && dotnet publish './Pandora.Engine/Pandora.Engine.csproj' \
        -c Release \
        -r linux-x64 \
        --self-contained false \
        -p:PublishSingleFile=false \
        -o ./build-linux) 2>&1 | tee "$log_root/build.log"

    step '4/4 - Install Pandora into Fluorine'
    [[ -x "$repo/build-linux/Pandora Behaviour Engine+" &&
       -s "$repo/build-linux/Pandora Behaviour Engine+.dll" &&
       -s "$repo/build-linux/Pandora Behaviour Engine+.runtimeconfig.json" &&
       -s "$repo/build-linux/FNIS.esp" &&
       -d "$repo/build-linux/Pandora_Engine" &&
       -d "$repo/build-linux/Nemesis_Engine" ]] ||
        die "Pandora build output is incomplete. See $log_root."

    stage=$(mktemp -d "$mods/.native-install.XXXXXX")
    cp -a -- "$repo/build-linux/." "$stage/"
    publish_directory "$stage" "$dest" "$git_root" "$mods" "$game_real" "$BACKUP_MODS"

    clear_screen
    printf '\nBUILD COMPLETE.\n'
    printf 'Source: %s\nMod:    %s\nLogs:   %s\n' "$repo" "$dest" "$log_root"
}

patch_pandora() {
    local repo=$1 game_real=$2
    local file block
    local services="$repo/Pandora.Engine/Platform/Services.cs"
    local manager="$repo/Pandora.Skyrim/Projects/ProjectManager.cs"
    local project="$repo/Pandora.Skyrim/Projects/Project.cs"

    for file in "$services" "$manager" "$project"; do
        safe_write_path "$file" "$game_real"
        [[ -f "$file" ]] || die "Patch target not found: $file"
    done

    # Check the locator block before replacing it.
    block=$(sed -n '/^[[:space:]]*\.AddSingleton<IGameLocator>(sp => new CompositeGameLocator(\[$/,/^[[:space:]]*\]));$/p' "$services" | sed 's/^[[:space:]]*//')
    [[ "$block" == "$(printf '%s\n' \
        '.AddSingleton<IGameLocator>(sp => new CompositeGameLocator([' \
        'sp.GetRequiredService<CommandLineGameLocator>(),' \
        'sp.GetRequiredService<SteamGameLocator>(),' \
        'sp.GetRequiredService<GogGameLocator>(),' \
        'sp.GetRequiredService<RegistryGameLocator>(),' \
        ']));')" ]] || die "Game locator block has changed in $services"

    # Only use the command-line locator on Linux because IRegistry is Windows-only.
    sed -i '/^[[:space:]]*\.AddSingleton<IGameLocator>(sp => new CompositeGameLocator(\[$/,/^[[:space:]]*\]));$/c\
\t\t\t\t.AddSingleton<IGameLocator>(sp =>\
\t\t\t\t{\
\t\t\t\t\tif (!System.OperatingSystem.IsWindows())\
\t\t\t\t\t{\
\t\t\t\t\t\treturn new CompositeGameLocator([\
\t\t\t\t\t\t\tsp.GetRequiredService<CommandLineGameLocator>(),\
\t\t\t\t\t\t]);\
\t\t\t\t\t}\
\
\t\t\t\t\treturn new CompositeGameLocator([\
\t\t\t\t\t\tsp.GetRequiredService<CommandLineGameLocator>(),\
\t\t\t\t\t\tsp.GetRequiredService<SteamGameLocator>(),\
\t\t\t\t\t\tsp.GetRequiredService<GogGameLocator>(),\
\t\t\t\t\t\tsp.GetRequiredService<RegistryGameLocator>(),\
\t\t\t\t\t]);\
\t\t\t\t});' "$services"
    grep -Fq 'if (!System.OperatingSystem.IsWindows())' "$services" ||
        die "Could not patch $services"
    printf 'Patched: Platform/Services.cs\n'

    # Normalize project paths before opening files on Linux.
    [[ $(grep -cF 'public IProject? LoadProject(string projectFilePath)' "$manager" || true) == 1 &&
       $(grep -cF 'public IProject? LoadProjectHeader(string projectFilePath)' "$manager" || true) == 1 ]] ||
        die "Project loader methods have changed in $manager"
    sed -i \
        -e "/public IProject? LoadProject(string projectFilePath)/,/^[[:space:]]*lock (_projectMap)/s@^\([[:space:]]*\)lock (_projectMap)@\1projectFilePath = projectFilePath.Replace('\\\\\\\\', Path.DirectorySeparatorChar);\n\n\1lock (_projectMap)@" \
        -e "/public IProject? LoadProjectHeader(string projectFilePath)/,/^[[:space:]]*lock (_projectMap)/s@^\([[:space:]]*\)lock (_projectMap)@\1projectFilePath = projectFilePath.Replace('\\\\\\\\', Path.DirectorySeparatorChar);\n\n\1lock (_projectMap)@" \
        "$manager"
    [[ $(grep -cF "projectFilePath = projectFilePath.Replace('\\\\', Path.DirectorySeparatorChar);" "$manager" || true) == 2 ]] ||
        die "Could not patch both project loaders in $manager"
    printf 'Patched: ProjectManager.cs\n'

    # Normalize the character, skeleton and behavior paths stored in HKX projects.
    [[ $(grep -cF 'string characterFilePath = projectStringData.characterFilenames.First();' "$project" || true) == 1 &&
       $(grep -cE '^[[:space:]]*characterFile\.SkeletonFileName[[:space:]]*$' "$project" || true) == 1 &&
       $(grep -cE '^[[:space:]]*characterFile\.BehaviorFileName[[:space:]]*$' "$project" || true) == 1 ]] ||
        die "HKX path references have changed in $project"
    sed -i \
        -e "s@projectStringData\.characterFilenames\.First();@projectStringData.characterFilenames.First()\n\t\t\t.Replace('\\\\\\\\', Path.DirectorySeparatorChar);@" \
        -e "s@characterFile\.SkeletonFileName[[:space:]]*\$@characterFile.SkeletonFileName.Replace('\\\\\\\\', Path.DirectorySeparatorChar)@" \
        -e "s@characterFile\.BehaviorFileName[[:space:]]*\$@characterFile.BehaviorFileName.Replace('\\\\\\\\', Path.DirectorySeparatorChar)@" \
        "$project"
    [[ $(grep -cF ".Replace('\\\\', Path.DirectorySeparatorChar)" "$project" || true) == 3 ]] ||
        die "Could not patch all three HKX paths in $project"
    printf 'Patched: Project.cs\n'
}

# --- Cathedral Assets Optimizer ---

build_cathedral() {
    local git_root=$1 instance=$2 game_real=$3
    local mods="$instance/mods"

    local repo="$git_root/cathedral-assets-optimizer"
    local dest="$mods/Cathedral Assets Optimizer - Linux"
    local log_root="$git_root/native-builder-logs/Cathedral Assets Optimizer"
    local vcpkg_root="$repo/vcpkg"
    local build_dir="$repo/build/ninja-linux-prebuilt-qt"
    local stage commit path

    check_source_path "$repo" "$git_root" "$instance" "$game_real"
    for path in "$dest" "$log_root"; do
        safe_write_path "$path" "$game_real"
    done

    mkdir -p -- "$log_root"
    log_root=$(mktemp -d "$log_root/run.XXXXXX")

    step '1/5 - Cathedral Assets Optimizer source'
    clone_source "$repo" "$CO_REPO_URL" "$git_root" "$instance" "$game_real" --recursive

    # Use the tested source revision.
    git -C "$repo" switch --detach 3406f8e
    commit=$(git -C "$repo" rev-parse HEAD)
    printf 'Source revision: %s\n' "$commit"

    step '2/5 - Prepare vcpkg'
    git clone https://github.com/microsoft/vcpkg.git "$vcpkg_root"

    (cd "$vcpkg_root" && ./bootstrap-vcpkg.sh -disableMetrics) \
        2>&1 | tee "$log_root/vcpkg.log"

    step '3/5 - Apply Linux compatibility fixes and configure'
    patch_cathedral "$repo" "$vcpkg_root" \
        2>&1 | tee "$log_root/configure.log"

    step "4/5 - Native build ($JOBS parallel jobs)"
    cmake --build "$build_dir" --parallel "$JOBS" \
        2>&1 | tee "$log_root/build.log"

    step '5/5 - Install Cathedral Assets Optimizer into Fluorine'
    [[ -x "$build_dir/src/Cathedral_Assets_Optimizer" ]] ||
        die "Cathedral Assets Optimizer build output is incomplete. See $log_root."

    LC_ALL=C ldd "$build_dir/src/Cathedral_Assets_Optimizer" | tee "$log_root/ldd.log"

    if grep -q 'not found' "$log_root/ldd.log"; then
        die 'Missing shared library in Cathedral Assets Optimizer; package not installed.'
    fi

    stage=$(mktemp -d "$mods/.native-install.XXXXXX")

    install -m 755 "$build_dir/src/Cathedral_Assets_Optimizer" "$stage/"

    publish_directory "$stage" "$dest" "$git_root" "$mods" "$game_real" "$BACKUP_MODS"

    clear_screen
    printf '\nBUILD COMPLETE.\n'
    printf 'Source: %s\nMod:    %s\nLogs:   %s\n' "$repo" "$dest" "$log_root"
}

patch_cathedral() {
    local repo=$1 vcpkg_root=$2

    # Load TBB before Qt to prevent the emit macro conflict.
    # Link TBB and disable debugging and sanitizer flags.
    (
        cd "$repo"

        export VCPKG_ROOT="$vcpkg_root"
        export Qt6_DIR=/usr/lib/cmake/Qt6

        cmake --preset ninja-linux-prebuilt-qt \
            -DCMAKE_BUILD_TYPE=Release \
            -DBUILD_TESTING=OFF \
            -DCMAKE_CXX_FLAGS="-include oneapi/tbb/profiling.h" \
            -DCMAKE_EXE_LINKER_FLAGS="" \
            -DCMAKE_CXX_STANDARD_LIBRARIES="-ltbb"
    )
}

# --- Common helpers ---

die() { printf '\nERROR: %s\n' "$*" >&2; exit 1; }

step() { printf '\n==> %s\n' "$*"; }

trap 'printf "\nFailed at line %s (exit code %s). Check the output and build logs.\n" "$LINENO" "$?" >&2' ERR

clear_screen() {
    if [[ -t 1 && -n "${TERM:-}" && "$TERM" != dumb ]]; then
        clear 2>/dev/null || true
    fi
}

pause_screen() {
    if [[ -t 0 && -t 1 ]]; then
        printf '\nPress Enter to continue...'
        IFS= read -r _ || true
    fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    main_menu
fi

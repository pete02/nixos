set -euo pipefail

check() {
    check_command() {
        local name="$1"

        echo "Checking ${name}..."
        if ! command -v "$name" >/dev/null; then
            echo "ERROR: ${name} not found in PATH"
            return 1
        fi
    }

    check_command git || return 1
    check_command stat || return 1
    check_command find || return 1
    check_command sort || return 1
    check_command grep || return 1
    check_command hostname || return 1
    check_command nvd || return 1
    check_command date || return 1
    check_command readlink || return 1
    check_command nix || return 1
    check_command nixos-rebuild || return 1

    echo "All checks passed."
}

if [[ "${1:-}" == "--check" ]]; then
    check
    exit $?
fi

HOSTNAME=$(hostname)
UNSTABLE_BRANCH="rebuild-unstable/$HOSTNAME"
CONFIG_FOLDER=/etc/nixos
GIT_USER=$(stat -c '%U' "$CONFIG_FOLDER/.git")
COMMITTED=0
REBOOT_REQUIRED=0

git_cmd() {
    if [[ $EUID -eq 0 ]]; then
        sudo -H -u "$GIT_USER" git "$@"
    else
        git "$@"
    fi
}

as_root() {
    if [[ $EUID -eq 0 ]]; then
        "$@"
    else
        sudo "$@"
    fi
}

check_host_isolation() {
    local host_root="modules/hosts"
    local failed=0

    mapfile -t hosts < <(
        find "$host_root" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort
    )

    for host in "${hosts[@]}"; do
        for other in "${hosts[@]}"; do
            [[ "$host" == "$other" ]] && continue
            if grep -RInP "(?<![[:alnum:]_.-])${other}(?![[:alnum:]_.-])" \
                "$host_root/$host" >/dev/null; then
                echo "❌ '$other' referenced inside $host_root/$host"
                grep -RInP "(?<![[:alnum:]_.-])${other}(?![[:alnum:]_.-])" \
                    "$host_root/$host"
                failed=1
            fi
        done
    done

    (( failed == 0 ))
}

validate_config() {
    echo "Running flake checks..."
    nix flake check "$CONFIG_FOLDER"

    echo "Formatting..."
    nix fmt "$CONFIG_FOLDER"
}

# True if the new system's kernel or modules (including NVIDIA)
# differ from the ones the machine booted with.
needs_reboot() {
    local new_system="$1" item
    for item in kernel kernel-modules; do
        if [[ "$(readlink -f "/run/booted-system/$item")" != "$(readlink -f "$new_system/$item")" ]]; then
            return 0
        fi
    done
    return 1
}

rebuild_function() {
    # Explicit returns: set -e is ignored inside an `if` condition.
    local new_system action=switch

    new_system=$(nix build --no-link --print-out-paths --impure \
        "$CONFIG_FOLDER#nixosConfigurations.$HOSTNAME.config.system.build.toplevel") || return 1

    if needs_reboot "$new_system"; then
        echo "Kernel or modules changed: using 'boot' instead of 'switch'."
        action=boot
        REBOOT_REQUIRED=1
    fi

    as_root nixos-rebuild "$action" --flake "$CONFIG_FOLDER#$HOSTNAME" --impure
}

handle_success() {
    echo "Rebuild successful"

    mapfile -t system_links < <(
        find /nix/var/nix/profiles \
            -maxdepth 1 \
            -type l \
            -name 'system-*-link' \
            -printf '%p\n' |
            sort -V
    )

    mkdir -p "$CONFIG_FOLDER/diffs"
    local diff_file="$CONFIG_FOLDER/diffs/$HOSTNAME-diff.txt"

    if (( ${#system_links[@]} >= 2 )); then
        nvd diff "${system_links[-2]}" "${system_links[-1]}" > "$diff_file"
        cat "$diff_file"
        git_cmd add "$diff_file"
    fi

    # Only amend a commit made by this run; older ones may already be pushed.
    if ! git_cmd diff --cached --quiet; then
        if (( COMMITTED )); then
            git_cmd commit --amend --no-edit
        else
            git_cmd commit -m "Rebuild diff for $HOSTNAME: $(date '+%Y-%m-%d %H:%M:%S')"
        fi
    fi

    if [[ "$CURRENT_BRANCH" == "$UNSTABLE_BRANCH" ]]; then
        git_cmd push origin "$UNSTABLE_BRANCH"
        git_cmd checkout master
        git_cmd pull --rebase origin master
        git_cmd merge --no-ff "$UNSTABLE_BRANCH" -m "Merge successful rebuild from $UNSTABLE_BRANCH"
        git_cmd push origin master
        git_cmd push origin --delete "$UNSTABLE_BRANCH"
    else
        git_cmd pull --rebase origin master
        git_cmd push origin master
    fi

    if (( REBOOT_REQUIRED )); then
        echo "⚠️  Reboot required to activate the new system."
    fi
}

handle_failure() {
    echo "Rebuild failed, not pushing to master."
    if [[ "$CURRENT_BRANCH" != "$UNSTABLE_BRANCH" ]]; then
        # Stale unstable branch from a previous failure: recreate from current
        git_cmd push origin --delete "$UNSTABLE_BRANCH" 2>/dev/null || true
        git_cmd branch -D "$UNSTABLE_BRANCH" 2>/dev/null || true
        git_cmd checkout -b "$UNSTABLE_BRANCH"
    fi
    git_cmd commit -am "Rebuild failed on $HOSTNAME: $(date '+%Y-%m-%d %H:%M:%S')" || echo "No changes to commit."

    # Commit first, then rebase: pulling with a dirty tree fails.
    if [[ "$CURRENT_BRANCH" == "$UNSTABLE_BRANCH" ]]; then
        git_cmd pull --rebase origin "$UNSTABLE_BRANCH"
    fi
    git_cmd push -u origin "$UNSTABLE_BRANCH"
}

cd "$CONFIG_FOLDER"
validate_config
git_cmd add "$CONFIG_FOLDER/."

# Shows your changes
git_cmd diff --cached -U0 -- '*.nix'

if git_cmd commit -m "Rebuild on $HOSTNAME: $(date '+%Y-%m-%d %H:%M:%S')"; then
    COMMITTED=1
else
    echo "No changes to commit."
fi

CURRENT_BRANCH=$(git_cmd rev-parse --abbrev-ref HEAD)
echo "Rebuilding system for $HOSTNAME..."
echo "Please insert password for nixos-rebuild"

if rebuild_function; then
    handle_success
else
    handle_failure
    exit 1
fi
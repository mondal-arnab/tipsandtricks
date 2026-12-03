#!/usr/bin/env bash
set -euo pipefail

project_dir="${1:-$PWD}"
if [[ ! -d "$project_dir" ]]; then
    printf 'Project directory not found: %s\n' "$project_dir" >&2
    exit 1
fi
project_dir="$(cd "$project_dir" && pwd)"
shopt -s nullglob
projects=("$project_dir"/*.csproj)

if [[ ${#projects[@]} -ne 1 ]]; then
    printf 'Expected exactly one .csproj in %s; found %s.\n' "$project_dir" "${#projects[@]}" >&2
    exit 1
fi
for tool in adb emulator dotnet; do
    if ! command -v "$tool" >/dev/null 2>&1; then
        printf '%s was not found on PATH. Check setup.sh and Android SDK paths.\n' "$tool" >&2
        exit 1
    fi
done

if command -v android >/dev/null 2>&1; then
    android emulator list
fi
available_avds="$(emulator -list-avds)"
if [[ -z "$available_avds" ]]; then
    printf 'No AVDs found. Create an Android 36 AVD in Android Studio Device Manager first.\n' >&2
    exit 1
fi
if ! command -v android >/dev/null 2>&1; then
    printf 'Available AVDs:\n%s\n' "$available_avds"
fi

read -r -p 'AVD name to start: ' avd_name
if ! grep -Fxq -- "$avd_name" <<<"$available_avds"; then
    printf 'AVD not found: %s\n' "$avd_name" >&2
    exit 1
fi

find_avd_serial() {
    local serial state name
    while read -r serial state _; do
        [[ "$serial" == emulator-* && "$state" == device ]] || continue
        name="$(adb -s "$serial" emu avd name 2>/dev/null | tail -n 1 | tr -d '\r')"
        if [[ "$name" == "$avd_name" ]]; then
            printf '%s\n' "$serial"
            return 0
        fi
    done < <(adb devices | tail -n +2)
    return 1
}

device_serial="$(find_avd_serial || true)"
legacy_emulator_pid=''
if [[ -z "$device_serial" ]]; then
    if command -v android >/dev/null 2>&1; then
        android emulator start "$avd_name"
    else
        log_dir="${XDG_CACHE_HOME:-$HOME/.cache}"
        mkdir -p "$log_dir"
        emulator -avd "$avd_name" >"$log_dir/maui-android-emulator.log" 2>&1 &
        legacy_emulator_pid=$!
    fi
fi

for ((attempt = 0; attempt < 180; attempt++)); do
    if [[ -n "$legacy_emulator_pid" ]] && ! kill -0 "$legacy_emulator_pid" 2>/dev/null; then
        printf 'Emulator exited before boot completed. Log:\n' >&2
        cat "${XDG_CACHE_HOME:-$HOME/.cache}/maui-android-emulator.log" >&2
        exit 1
    fi
    device_serial="$(find_avd_serial || true)"
    if [[ -n "$device_serial" ]] &&
        [[ "$(adb -s "$device_serial" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" == '1' ]]; then
        break
    fi
    sleep 2
done

if [[ -z "$device_serial" ]] ||
    [[ "$(adb -s "$device_serial" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" != '1' ]]; then
    printf 'AVD %s did not finish booting. Check Android Studio and emulator logs.\n' "$avd_name" >&2
    if ! command -v android >/dev/null 2>&1; then
        printf 'Emulator log: %s/maui-android-emulator.log\n' "${XDG_CACHE_HOME:-$HOME/.cache}" >&2
    fi
    exit 1
fi

printf 'Running on %s (%s).\n' "$avd_name" "$device_serial"
dotnet workload restore "${projects[0]}"
dotnet build "${projects[0]}" -t:Run -f net10.0-android -p:AdbTarget="$device_serial"

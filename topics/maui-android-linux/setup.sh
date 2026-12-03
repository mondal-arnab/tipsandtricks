#!/usr/bin/env bash
set -euo pipefail

if [[ ! -x /usr/bin/apt-get ]]; then
    printf 'This setup script is for Ubuntu or Linux Mint (apt-based systems).\n' >&2
    exit 1
fi

sudo apt-get update
sudo apt-get install -y ca-certificates curl openjdk-17-jdk

DOTNET_ROOT="$HOME/.dotnet"
mkdir -p "$DOTNET_ROOT"
installer="$(mktemp)"
code_deb=''
cleanup() {
    rm -f "$installer"
    if [[ -n "$code_deb" ]]; then
        rm -f "$code_deb"
    fi
}
trap cleanup EXIT
curl -fsSL https://dot.net/v1/dotnet-install.sh -o "$installer"
bash "$installer" --channel 10.0 --install-dir "$DOTNET_ROOT"

export DOTNET_ROOT
export PATH="$DOTNET_ROOT:$DOTNET_ROOT/tools:$PATH"

javac_17=''
for candidate in /usr/lib/jvm/java-17-openjdk-*/bin/javac; do
    if [[ -x "$candidate" ]]; then
        javac_17="$candidate"
        break
    fi
done
if [[ -z "$javac_17" ]]; then
    printf 'Could not locate the installed JDK 17 javac executable.\n' >&2
    exit 1
fi
JAVA_HOME="$(dirname "$(dirname "$(readlink -f "$javac_17")")")"
ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
export JAVA_HOME ANDROID_HOME
export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"

dotnet workload install maui-android

bashrc="$HOME/.bashrc"
marker='# tipsandtricks MAUI Android environment'
if ! grep -Fq "$marker" "$bashrc"; then
    {
        printf '%s\n' "$marker"
        printf 'export DOTNET_ROOT=%q\n' "$DOTNET_ROOT"
        printf 'export ANDROID_HOME=%q\n' "$ANDROID_HOME"
        printf 'export JAVA_HOME=%q\n' "$JAVA_HOME"
        cat <<'EOF'
export PATH="$DOTNET_ROOT:$DOTNET_ROOT/tools:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
EOF
    } >> "$bashrc"
fi

if ! command -v code >/dev/null 2>&1; then
    case "$(dpkg --print-architecture)" in
        amd64) code_package='linux-deb-x64' ;;
        arm64) code_package='linux-deb-arm64' ;;
        *)
            printf 'VS Code auto-install is not configured for this CPU architecture.\n' >&2
            code_package=''
            ;;
    esac

    if [[ -n "$code_package" ]]; then
        code_deb="$(mktemp --suffix=.deb)"
        curl -fsSL "https://code.visualstudio.com/sha/download?build=stable&os=$code_package" -o "$code_deb"
        sudo apt-get install -y "$code_deb"
    fi
fi

sdkmanager=''
android_sdk_ready=false
if [[ -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]]; then
    sdkmanager="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
elif command -v sdkmanager >/dev/null 2>&1; then
    sdkmanager="$(command -v sdkmanager)"
fi

if [[ -n "$sdkmanager" ]]; then
    "$sdkmanager" --licenses
    sdk_packages=(
        'platform-tools'
        'platforms;android-36'
        'build-tools;36.0.0'
        'emulator'
    )
    if [[ "$(uname -m)" == 'x86_64' ]]; then
        sdk_packages+=('system-images;android-36;google_apis;x86_64')
    else
        printf 'Install a system image compatible with this host from Android Studio SDK Manager.\n'
    fi
    "$sdkmanager" --install "${sdk_packages[@]}"
    android_sdk_ready=true
else
    printf '\nAndroid Studio was not found with SDK command-line tools at:\n  %s\n' "$ANDROID_HOME"
    printf 'Install Android Studio, then SDK Command-line Tools (latest), and rerun this script.\n'
fi

if [[ "$android_sdk_ready" == true ]]; then
    printf '\nSetup complete. Open a new terminal (or run: source ~/.bashrc).\n'
else
    printf '\n.NET, JDK, and VS Code setup complete; Android SDK packages are still pending.\n'
fi
printf 'Install the C# Dev Kit and .NET MAUI extensions from VS Code Extensions.\n'
printf 'Create an API 36 AVD in Android Studio Device Manager before running run.sh.\n'

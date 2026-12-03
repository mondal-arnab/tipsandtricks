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
if ! command -v dotnet >/dev/null 2>&1; then
    printf 'dotnet was not found. Run setup.sh and open a new terminal.\n' >&2
    exit 1
fi

dotnet workload restore "${projects[0]}"
dotnet restore "${projects[0]}"
dotnet build "${projects[0]}" -f net10.0-android

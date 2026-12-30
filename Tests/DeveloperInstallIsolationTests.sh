#!/bin/zsh
# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright (C) 2026 Vorssaint

set -euo pipefail
cd "$(dirname "$0")/.."
install_test_dir=$(mktemp -d)
trap 'command rm -rf "$install_test_dir"' EXIT

# Run the real installation block against disposable bundles. No process is
# stopped and no app under /Applications is read, removed or installed.
sed -n '/^if (( INSTALL )); then$/,$p' build.sh \
    | sed 's|/Applications|$install_test_dir/Applications|g' > "$install_test_dir/install.zsh"
[[ -s "$install_test_dir/install.zsh" ]]
mkdir -p "$install_test_dir/Applications" "$install_test_dir/stage"
print new > "$install_test_dir/stage/content"
INSTALL=1
STAGE="$install_test_dir/stage"
stopped=()
signed=()
stop_process() { stopped+=("$1"); }
sign_installed_bundle() { signed+=("$1"); }

for DEV in 1 0; do
    stopped=()
    signed=()
    for name in Vorss 'Vorssaint Utils' Vorssaint 'Vorssaint (Developer)'; do
        mkdir -p "$install_test_dir/Applications/$name.app"
        print original > "$install_test_dir/Applications/$name.app/content"
    done
    if (( DEV )); then
        APP_NAME='Vorssaint (Developer)'
        EXECUTABLE=VorssaintDeveloper
    else
        APP_NAME=Vorssaint
        EXECUTABLE=Vorssaint
    fi
    source "$install_test_dir/install.zsh"
    [[ "$(cat "$install_test_dir/Applications/$APP_NAME.app/content")" == new ]]
    [[ "${signed[*]}" == "$install_test_dir/Applications/$APP_NAME.app" ]]
    if (( DEV )); then
        [[ "${stopped[*]}" == VorssaintDeveloper ]]
        for name in Vorss 'Vorssaint Utils' Vorssaint; do
            [[ "$(cat "$install_test_dir/Applications/$name.app/content")" == original ]]
        done
    else
        [[ "${stopped[*]}" == 'Vorssaint Vorss VorssaintUtils' ]]
        [[ ! -e "$install_test_dir/Applications/Vorss.app" ]]
        [[ ! -e "$install_test_dir/Applications/Vorssaint Utils.app" ]]
        [[ "$(cat "$install_test_dir/Applications/Vorssaint (Developer).app/content")" == original ]]
    fi
done

# An installed copy is signed again only when its signature no longer holds.
for name in installed_signature_holds sign_installed_bundle; do
    sed -n "/^$name() {\$/,/^}\$/p" build.sh
done > "$install_test_dir/signing.zsh"
source "$install_test_dir/signing.zsh"
wait_for_install_metadata() { :; }
resigned=()
sign_bundle() { resigned+=("$1"); }
signed_app="$install_test_dir/Signed.app"
mkdir -p "$signed_app/Contents/MacOS" "$signed_app/Contents/Resources"
cp /usr/bin/true "$signed_app/Contents/MacOS/Signed"
print original > "$signed_app/Contents/Resources/content"
plutil -create xml1 "$signed_app/Contents/Info.plist"
plutil -insert CFBundleExecutable -string Signed "$signed_app/Contents/Info.plist"
plutil -insert CFBundleIdentifier -string com.vorssaint.tests.signed "$signed_app/Contents/Info.plist"
codesign --force --sign - "$signed_app" 2>/dev/null
sign_installed_bundle "$signed_app"
(( ${#resigned} == 0 ))
print changed > "$signed_app/Contents/Resources/content"
sign_installed_bundle "$signed_app"
[[ "${resigned[*]}" == "$signed_app" ]]
print 'DEVELOPER INSTALL ISOLATION TESTS OK'

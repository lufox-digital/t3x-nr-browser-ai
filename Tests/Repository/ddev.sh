#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# SPDX-FileCopyrightText: Lufox Digital GmbH

set -euo pipefail

fail() {
    printf 'FAIL: %s\n' "$*" >&2
    exit 1
}

assert_file() {
    test -f "$1" || fail "missing file: $1"
}

assert_executable() {
    test -x "$1" || fail "not executable: $1"
}

assert_contains() {
    local file=$1
    local pattern=$2
    rg -q --fixed-strings -- "$pattern" "$file" \
        || fail "$file does not contain: $pattern"
}

assert_not_contains() {
    local file=$1
    local pattern=$2
    if rg -q --fixed-strings -- "$pattern" "$file"; then
        fail "$file unexpectedly contains: $pattern"
    fi
}

config=.ddev/config.yaml
compose=.ddev/docker-compose.web.yaml
landing=.ddev/web-build/index.html

assert_file "$config"
assert_file .ddev/.gitignore
assert_file "$compose"
assert_file .ddev/web-build/Dockerfile
assert_file "$landing"

assert_contains "$config" 'name: nr-browser-ai'
assert_contains "$config" 'no_project_mount: true'
assert_contains "$config" 'webserver_type: apache-fpm'
for version in v12 v13 v14; do
    assert_contains "$config" "- ${version}.nr-browser-ai"
    assert_contains "$compose" "- ${version}-data:/var/www/html/${version}"
    assert_contains "$compose" "name: \"\${DDEV_SITENAME}-${version}-data\""

    vhost=".ddev/apache/${version}.conf"
    command=".ddev/commands/web/install-${version}"
    assert_file "$vhost"
    assert_file "$command"
    assert_executable "$command"
    assert_contains "$vhost" "DocumentRoot /var/www/html/${version}/public"
    assert_contains "$vhost" "ServerAlias ${version}.\${DDEV_SITENAME}.ddev.site"
    assert_contains "$command" "/mnt/ddev_config/commands/web/_install-typo3 ${version}"
done

assert_contains "$compose" 'source: ../'
assert_contains "$compose" 'target: /var/www/nr_browser_ai'
assert_contains "$compose" 'EXTENSION_KEY=nr_browser_ai'
assert_contains "$compose" 'PACKAGE_NAME=netresearch/nr-browser-ai'
assert_contains "$compose" 'TYPO3_SETUP_ADMIN_USERNAME=admin'
assert_contains "$compose" 'TYPO3_SETUP_ADMIN_PASSWORD=Joh316!!'
assert_contains "$compose" 'TYPO3_CONTEXT=Development'

installer=.ddev/commands/web/_install-typo3
assert_file "$installer"
assert_executable "$installer"
assert_file Tests/Repository/ddev-installer.sh
assert_executable Tests/Repository/ddev-installer.sh
assert_contains "$installer" 'TYPO3_SETUP_ADMIN_USERNAME'
assert_contains "$installer" 'TYPO3_SETUP_ADMIN_PASSWORD'
assert_contains "$installer" 'if test "$#" -ne 1'
assert_contains "$installer" 'v12) TYPO3_VERSION='
assert_contains "$installer" 'v13) TYPO3_VERSION='
assert_contains "$installer" 'v14) TYPO3_VERSION='
# The dollar-prefixed values below are literal installer contracts.
# shellcheck disable=SC2016
assert_contains "$installer" 'INSTALL_DIR="/var/www/html/$VERSION"'
# shellcheck disable=SC2016
assert_contains "$installer" 'DB_NAME=$VERSION'
assert_contains "$installer" '/var/www/html/v12:v12|/var/www/html/v13:v13|/var/www/html/v14:v14'
assert_contains "$installer" 'database_is_healthy()'
assert_contains "$installer" 'reset_database()'
assert_contains "$installer" 'DROP DATABASE IF EXISTS'
assert_contains "$installer" 'TEMPLATE_UID=900001'
assert_contains "$installer" 'CONTENT_UID=900001'
assert_contains "$installer" 'reserved_collision_count='
assert_contains "$installer" 'Refusing to overwrite non-DDEV records at reserved IDs'
assert_contains "$installer" 'ON DUPLICATE KEY UPDATE'
assert_contains "$installer" "title = 'Main TypoScript Rendering'"
# The dollar-prefixed values below are literal installer contracts.
# shellcheck disable=SC2016
assert_contains "$installer" 'composer config --working-dir="$INSTALL_DIR" repositories.nr_browser_ai path "$EXTENSION_PATH"'
assert_contains "$installer" 'composer install --working-dir="$INSTALL_DIR" --no-progress --no-interaction'
assert_contains "$installer" 'vendor/bin/typo3 cache:flush'
assert_contains "$installer" 'data-nr-browser-ai-root'
assert_not_contains "$installer" 'tt_content.nrbrowserai_assistant = COA'

assert_contains "$installer" 'audit.block-insecure false'
assert_contains "$installer" 'platform.php 8.2.0'
# The dollar-prefixed value below is a literal installer contract.
# shellcheck disable=SC2016
assert_contains "$installer" '--admin-user-password="$TYPO3_SETUP_ADMIN_PASSWORD"'
assert_contains "$installer" '--server-type=apache'
assert_contains "$installer" 'SECURITY WARNING'
assert_contains "$installer" "typo3/minimal:\${TYPO3_VERSION}"
assert_contains "$installer" "typo3/cms-install:\${TYPO3_VERSION}"

probe_line=$(rg -n '^marker_count=' "$installer" | cut -d: -f1)
marker_line=$(rg -n --fixed-strings 'touch "$MARKER"' "$installer" | cut -d: -f1)
test "$probe_line" -lt "$marker_line" \
    || fail "success marker must only be written after the frontend probe"

for command_name in install-all setup; do
    command=".ddev/commands/web/${command_name}"
    assert_file "$command"
    assert_executable "$command"
done
assert_contains .ddev/commands/web/install-all 'ddev install-v12'
assert_contains .ddev/commands/web/install-all 'ddev install-v13'
assert_contains .ddev/commands/web/install-all 'ddev install-v14'

assert_contains "$landing" '#2563EB'
assert_contains "$landing" '#15171C'
assert_contains "$landing" '#F5F3EE'
assert_contains "$landing" "'Manrope'"
assert_contains "$landing" "'IBM Plex Sans'"
assert_contains "$landing" 'https://www.lufox.de/en/imprint/'
assert_contains "$landing" 'https://www.lufox.de/en/data-protection/'
assert_not_contains "$landing" '#2F99A4'
assert_not_contains "$landing" '#FF4D00'
assert_not_contains "$landing" 'Netresearch'
assert_contains "$landing" 'https://www.lufox.de/'
assert_contains "$landing" 'Lufox Digital GmbH'
assert_contains "$landing" 'admin'
assert_contains "$landing" 'Joh316!!'
assert_contains "$landing" ':focus-visible'
assert_not_contains "$landing" 'fonts.googleapis.com'
assert_not_contains "$landing" 'docs.nr-browser-ai.ddev.site'
# Logos: the header carries the light-surface logo and the dark-surface logo
# and shows the one matching prefers-color-scheme; the footer sits on the dark
# surface in both schemes and carries the dark-surface logo. No other SVG.
landing_header=$(sed -n '/^<header>/,/^<\/header>/p' "$landing")
landing_footer=$(sed -n '/^<footer>/,/^<\/footer>/p' "$landing")
logo_light='<path fill="#000000" d="M220.4742'
logo_dark='<path fill="#FFFFFF" d="M220.4742'
count_fixed() {
    { rg -o --fixed-strings -- "$1" || true; } | wc -l
}
test "$(rg -o '<svg(?:[ >])' "$landing" | wc -l)" -eq 3 \
    || fail "landing page must contain exactly three logo SVGs (header light, header dark, footer)"
test "$(count_fixed '<svg xmlns="http://www.w3.org/2000/svg" width="1340" height="335" viewBox="134.3 94.6 1340.4 335.4">' < "$landing")" -eq 3 \
    || fail "every landing page SVG must be an unchanged Lufox horizontal logo"
test "$(count_fixed "$logo_light" <<< "$landing_header")" -eq 1 \
    || fail "landing page header must contain the light-surface logo exactly once"
test "$(count_fixed "$logo_dark" <<< "$landing_header")" -eq 1 \
    || fail "landing page header must contain the dark-surface logo exactly once"
test "$(count_fixed "$logo_dark" <<< "$landing_footer")" -eq 1 \
    || fail "landing page footer must contain the dark-surface logo exactly once"
test "$(count_fixed "$logo_light" <<< "$landing_footer")" -eq 0 \
    || fail "landing page footer must not contain the light-surface logo"
test "$(count_fixed '<path fill="#2563EB" d="M423.4276,97.6833' < "$landing")" -eq 3 \
    || fail "every landing page logo must keep the brand-blue head"
assert_file demo/lufox_horizontal_schwarz-blau.svg
assert_contains "$landing" "$(cat demo/lufox_horizontal_schwarz-blau.svg)"
assert_contains "$landing" '<meta name="color-scheme" content="light dark">'
assert_contains "$landing" '@media (prefers-color-scheme: dark)'

for version in v12 v13 v14; do
    assert_contains "$landing" "https://${version}.nr-browser-ai.ddev.site/"
    assert_contains "$landing" "https://${version}.nr-browser-ai.ddev.site/typo3/"
done

unexpected_urls=$(
    rg -o 'https://[a-z0-9.-]+\.ddev\.site/?' .ddev \
        | sed 's#^[^:]*:##' \
        | sort -u \
        | rg -v '^https://(v12\.|v13\.|v14\.)?nr-browser-ai\.ddev\.site/?$' \
        || true
)
test -z "$unexpected_urls" \
    || fail "unexpected DDEV URL(s): ${unexpected_urls}"

printf 'DDEV repository contract verified.\n'

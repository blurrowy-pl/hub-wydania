#!/bin/bash
# Pierwsza instalacja huba na nowym komputerze. Pobiera najnowszą wersję, sprawdza jej podpis i uruchamia instalator z paczki.
# tools/wydaj.sh wpisuje tu adres i klucz. Całość jest w funkcji, żeby urwane pobieranie skryptu nie wykonało jego połowy.
set -euo pipefail
hub_install() {
    local address="https://raw.githubusercontent.com/blurrowy-pl/hub-wydania/main" work list version file size digest have
    local plugins="${HUBN_PLUGIN_ROOT:-/Library/Application Support/Blackmagic Design/DaVinci Resolve/Workflow Integration Plugins}"
    fail() { echo "" >&2; echo "$1" >&2; exit 1; }
    [ "$(uname)" = Darwin ] || fail "Hub działa tylko na Macu."
    [ -d "/Applications/DaVinci Resolve/DaVinci Resolve.app" ] || fail "Nie widzę DaVinci Resolve. Zainstaluj DaVinci Resolve Studio, uruchom je raz i spróbuj ponownie."
    work="$(mktemp -d)"
    trap "code=\$?; rm -rf '$work'; exit \$code" EXIT
    get() { /usr/bin/curl -fsSL --retry 3 --connect-timeout 20 --max-filesize "$3" -o "$2" "$1" || fail "Pobieranie się nie udało. Sprawdź internet i spróbuj ponownie."; }
    value() { /usr/bin/plutil -extract "$2" raw -o - "$1" 2>/dev/null || fail "Lista wersji jest uszkodzona. Spróbuj ponownie za kilka minut."; }
    get "$address/najnowsza.json?t=$(date +%s)" "$work/lista.json" 65536
    list="$work/dane.json"
    printf '%s' "$(value "$work/lista.json" dane)" > "$list"
    printf '%s' "$(value "$work/lista.json" podpis)" | /usr/bin/base64 -D > "$work/podpis" || fail "Podpis jest uszkodzony."
    cat > "$work/klucz.pem" <<'KEY'
-----BEGIN PUBLIC KEY-----
MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEV4cOds4bkcW/qFtoGm6YBFEtJyG5
hWXP/Qgl4MxqR/tQZLkZVE+eikyLKpHHFz4bi1u0JeHhVqEKQsVc+KvaPw==
-----END PUBLIC KEY-----
KEY
    /usr/bin/openssl dgst -sha256 -verify "$work/klucz.pem" -signature "$work/podpis" "$list" > /dev/null 2>&1 || fail "Ta wersja nie ma prawidłowego podpisu, więc jej nie instaluję."
    version="$(value "$list" wersja)"; file="$(value "$list" plik)"; size="$(value "$list" rozmiar)"; digest="$(value "$list" sha256)"
    if [ "$(printf '%s\n%s\n' "$(value "$list" macos)" "$(sw_vers -productVersion)" | sort -t. -k1,1n -k2,2n -k3,3n | head -1)" != "$(value "$list" macos)" ]; then fail "Hub potrzebuje macOS $(value "$list" macos) albo nowszego."; fi
    # Podpis ma też każda dawna wersja, więc podstawiona stara lista nie może cofnąć zainstalowanego huba.
    have="$(/usr/bin/plutil -extract version raw -o - "$plugins/com.hub.panel/package.json" 2>/dev/null || true)"
    if [[ "$have" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && [ "$have" != "$version" ] && [ "$(printf '%s\n%s\n' "$have" "$version" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)" = "$have" ]; then fail "Masz nowszy hub, ${have}, więc nie instaluję ${version}."; fi
    echo "Pobieram hub ${version}…"
    get "$address/$file" "$work/hub.zip" "$size"
    [ "$(/usr/bin/shasum -a 256 "$work/hub.zip" | cut -d' ' -f1)" = "$digest" ] || fail "Pobrany plik jest uszkodzony. Spróbuj ponownie."
    /usr/bin/ditto -x -k "$work/hub.zip" "$work/hub"
    /bin/bash "$work/hub/plugin/install.sh"
    echo ""
    echo "Hub $version jest zainstalowany. Kolejne wersje pokażą się same w jego oknie."
}
hub_install

#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# Run on FreeBSD with a matching Plasma installation. No root access required.
set -eu
export LC_ALL=C
export SOURCE_DATE_EPOCH=${SOURCE_DATE_EPOCH:-1767225600}
umask 022

out=${1:-"$PWD/dist"}
mkdir -p "$out"
out=$(realpath "$out")
cd "$(dirname "$0")"
name=plasma6-lumiwall
version=$(awk -F '"' '/"Version":/ {print $4}' package/metadata.json)
test -n "$version"
prefix=/usr/local
plugin=$prefix/share/plasma/wallpapers/org.gravityryu.lumiwall
licenses=$prefix/share/licenses/$name-$version
stage=$(mktemp -d "${TMPDIR:-/tmp}/lumiwall.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
trap 'exit 1' HUP INT TERM

for component in main config PauseMonitor VideoLayer; do
    test -f "package/contents/ui/$component.qml" || {
        echo "Missing QML component: $component" >&2
        exit 1
    }
done

mkdir -p "$stage$plugin/contents/ui" "$stage$plugin/contents/config" "$stage$licenses" "$stage$prefix/bin"
install -m 0755 lumiwall-backend.sh "$stage$prefix/bin/lumiwall-backend"
install -m 0644 LICENSE "$stage$licenses/LICENSE"
install -m 0644 package/metadata.json "$stage$plugin/metadata.json"
install -m 0644 package/contents/config/main.xml "$stage$plugin/contents/config/main.xml"
for file in package/contents/ui/*.qml package/contents/ui/*.js; do
    test -f "$file" || continue
    install -m 0644 "$file" "$stage$plugin/contents/ui/"
done

manifest=$stage/+MANIFEST
cat > "$manifest" <<END
name: "$name"
version: "$version"
origin: "x11-wm/$name"
comment: "Local MP4 video wallpaper for Plasma 6"
desc: "LumiWall plays silent video loops with a per-screen library and automatic pause."
maintainer: "local@localhost"
www: "UNKNOWN"
prefix: "$prefix"
licenselogic: "single"
licenses: ["BSD2CLAUSE"]
deps: {
END
for dep in plasma6-plasma-workspace qt6-multimedia; do
    pkg query '"%n": {origin: "%o", version: "%v"}' "$dep" >> "$manifest" || {
        echo "Install $dep before building." >&2
        exit 1
    }
done
{
    echo '}'
    echo 'files: {'
    printf '  "%s": {uname: "root", gname: "wheel", perm: "0755", sum: "%s"}\n' \
        "$prefix/bin/lumiwall-backend" "$(sha256 -q "$stage$prefix/bin/lumiwall-backend")"
    for file in "$stage$plugin/metadata.json" "$stage$plugin"/contents/*/* "$stage$licenses/LICENSE"; do
        printf '  "%s": {uname: "root", gname: "wheel", perm: "0644", sum: "%s"}\n' \
            "${file#"$stage"}" "$(sha256 -q "$file")"
    done
    echo '}'
    echo 'directories: {'
    for dir in "$plugin" "$plugin/contents" "$plugin/contents/config" "$plugin/contents/ui" "$licenses"; do
        printf '  "%s": {uname: "root", gname: "wheel", perm: "0755"}\n' "$dir"
    done
    echo '}'
} >> "$manifest"

pkg create -M "$manifest" -r "$stage" -o "$out"
echo "$out/$name-$version.pkg"

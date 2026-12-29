#!/bin/sh
# SPDX-License-Identifier: BSD-2-Clause
# Change only this user's plasmashell launch. No session-wide Qt settings.
set -eu
umask 077

fail() { echo "lumiwall-backend: $*" >&2; exit 1; }
[ "$(id -u)" != 0 ] || fail "请以当前桌面用户运行，不要使用 root。"
[ "$#" = 1 ] || fail "usage: lumiwall-backend enable|disable"
dir=${XDG_CONFIG_HOME:-"${HOME:?}/.config"}/autostart
case "$dir" in /*) ;; *) fail "配置目录必须是绝对路径。" ;; esac
file=org.kde.plasmashell.desktop
vendor=/usr/local/etc/xdg/autostart/$file
target=$dir/$file
marker='# LumiWall FFmpeg SHA256 '
[ ! -L "$target" ] || fail "保留已有的符号链接 $target"

case "$1" in
    enable)
        [ ! -e "$target" ] || fail "保留已有的用户配置 $target"
        [ "$(grep '^Exec=' "$vendor")" = 'Exec=/usr/local/bin/plasmashell' ] ||
            fail "系统启动命令与预期不符，未更改配置。"
        mkdir -p "$dir"
        tmp=$(mktemp "$dir/.lumiwall.XXXXXXXX")
        trap 'rm -f "$tmp"' EXIT
        trap 'exit 1' HUP INT TERM
        awk '$0 == "Exec=/usr/local/bin/plasmashell" {
            $0 = "Exec=/usr/bin/env QT_MEDIA_BACKEND=ffmpeg /usr/local/bin/plasmashell"
        } { print }' "$vendor" > "$tmp"
        # Record a checksum so disable still works after Plasma upgrades.
        checksum=$(sha256 -q "$tmp")
        printf '%s%s\n' "$marker" "$checksum" >> "$tmp"
        ln -h "$tmp" "$target" || fail "无法创建 $target"
        ;;
    disable)
        [ -f "$target" ] || fail "未找到 LumiWall 启动配置。"
        checksum=$(sed '$d' "$target" | sha256 -q)
        { sed '$d' "$target"; printf '%s%s\n' "$marker" "$checksum"; } | cmp -s - "$target" ||
            fail "保留已有或已修改的用户配置 $target"
        rm "$target"
        ;;
    *) fail "usage: lumiwall-backend enable|disable" ;;
esac
echo "已更新 Plasma 启动配置，注销并重新登录后生效。"

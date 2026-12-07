# Hyprland TTY Autostart
# Auto-launches Hyprland on tty1/tty2 after systemd getty autologin.

if status is-login
    # Prevent infinite recursion if Hyprland or a child spawns a login shell
    if not set -q IN_HYPRLAND_LOGIN_LAUNCHER
        set -l current_tty (tty)
        if string match -q '/dev/tty1' $current_tty; or string match -q '/dev/tty2' $current_tty
            if not set -q WAYLAND_DISPLAY; and not set -q DISPLAY
                set -gx IN_HYPRLAND_LOGIN_LAUNCHER 1
                ~/.config/hypr/scripts/hyprland-tty.fish
            end
        end
    end
end

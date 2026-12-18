{ config, pkgs, ... }:

{
  wayland.windowManager.hyprland = {
    enable = true;
    # Hyprland 0.57+ reads hyprland.lua; hyprland.conf is ignored.
    configType = "lua";

    # Home Manager adds the systemd session start/stop hooks automatically.
    extraConfig = ''
      -- Monitors
      -- REVIEW: scale = 1 suits a ~1080p panel. On a HiDPI laptop screen (1440p+ at
      -- 13-14") try scale = "auto", 1.25 or 1.5 (Hyprland wants scales that divide the
      -- resolution evenly). The waybar/mako/hyprlock pixel sizes scale with it.
      hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

      -- Look and feel
      -- Palette (shared with waybar, hyprlock, mako): base #2b303b, surface #3b4252,
      -- overlay #64727d, muted #9aa5b1, text #eceff4, accent #88c0d0 / #81a1c1,
      -- good #a3be8c, warning #ebcb8b, critical #bf616a. Rounding 10 matches the bar.
      hl.config({
        general = {
          gaps_in  = 2,
          gaps_out = 5,

          border_size = 2,
          col = {
            active_border   = { colors = { "rgba(88c0d0ee)", "rgba(81a1c1ee)" }, angle = 45 },
            inactive_border = "rgba(64727d66)",
          },
        },

        decoration = {
          rounding       = 10,
          rounding_power = 2,

          shadow = {
            enabled      = true,
            range        = 8,
            render_power = 3,
            color        = 0x661a1d23,
          },

          blur = {
            enabled  = true,
            size     = 6,
            passes   = 2,
            vibrancy = 0.1696,
          },
        },

        animations = {
          enabled = true,
        },

        misc = {
          -- awww draws the wallpaper; skip the built-in one so it doesn't flash at login.
          force_default_wallpaper = 0,
          disable_hyprland_logo   = true,
          disable_splash_rendering = true,
        },
      })

      -- Animations: short and smooth, not bouncy (speed is in 100 ms units).
      hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1},  {0.32, 1} } })
      hl.curve("almostLinear", { type = "bezier", points = { {0.5, 0.5}, {0.75, 1} } })
      hl.curve("linear",       { type = "bezier", points = { {0, 0},     {1, 1}    } })

      hl.animation({ leaf = "global",     enabled = true, speed = 10,  bezier = "default" })
      hl.animation({ leaf = "border",     enabled = true, speed = 5,   bezier = "easeOutQuint" })
      hl.animation({ leaf = "windows",    enabled = true, speed = 4,   bezier = "easeOutQuint" })
      hl.animation({ leaf = "windowsIn",  enabled = true, speed = 4,   bezier = "easeOutQuint", style = "popin 90%" })
      hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.5, bezier = "linear",       style = "popin 90%" })
      hl.animation({ leaf = "fade",       enabled = true, speed = 3,   bezier = "almostLinear" })
      hl.animation({ leaf = "layers",     enabled = true, speed = 3.5, bezier = "easeOutQuint", style = "fade" })
      hl.animation({ leaf = "workspaces", enabled = true, speed = 3,   bezier = "easeOutQuint", style = "slide" })

      -- Frosted glass behind the translucent waybar pills, rofi and notifications.
      -- ignore_alpha keeps the fully transparent bar background unblurred.
      hl.layer_rule({ name = "blur-waybar", match = { namespace = "^waybar$" },        blur = true, ignore_alpha = 0.3 })
      hl.layer_rule({ name = "blur-rofi",   match = { namespace = "^rofi$" },          blur = true, ignore_alpha = 0.3 })
      hl.layer_rule({ name = "blur-mako",   match = { namespace = "^notifications$" }, blur = true, ignore_alpha = 0.3 })

      -- Touchpad: three-finger horizontal swipe switches workspaces.
      hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

      -- Autostart
      hl.on("hyprland.start", function()
        hl.exec_cmd("hypridle")
        -- Polkit agent for GUI auth prompts (mounts, pkexec, etc.)
        hl.exec_cmd("${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent")
        hl.exec_cmd("awww-daemon")
        hl.exec_cmd("wallselect")
        hl.exec_cmd("wl-paste --type text --watch cliphist store")
        hl.exec_cmd("wl-paste --type image --watch cliphist store")
      end)

      -- Keybinds
      local mod = "SUPER"

      hl.bind(mod .. " + Return", hl.dsp.exec_cmd("alacritty"))
      hl.bind(mod .. " + W",      hl.dsp.exec_cmd("wallselect"))
      hl.bind(mod .. " + E",      hl.dsp.exec_cmd("thunar"))
      hl.bind(mod .. " + I",      hl.dsp.exec_cmd("firefox"))
      hl.bind(mod .. " + C",      hl.dsp.window.close())
      hl.bind(mod .. " + L",      hl.dsp.exec_cmd("hyprlock"))
      hl.bind(mod .. " + F",      hl.dsp.window.fullscreen({ mode = "maximized" }))
      hl.bind(mod .. " + SHIFT + Q", hl.dsp.exit())
      hl.bind(mod .. " + slash",  hl.dsp.exec_cmd("rofi -show drun"))
      -- REVIEW: sidebar-v2 shows elements as icons only, so clipboard text entries are
      -- only readable in the bottom "current entry" box. For a list view here, append
      -- -theme-str 'element { children: [element-text]; } listview { columns: 1; lines: 10; }'
      -- to the rofi call below.
      hl.bind(mod .. " + space",  hl.dsp.exec_cmd("cliphist list | rofi -dmenu | cliphist decode | wl-copy"))

      -- Workspaces 1-10 (key 0 = workspace 10)
      for i = 1, 10 do
        local key = i % 10
        hl.bind(mod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
        hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
      end

      -- Media / brightness (bindel = locked + repeating, bindl = locked)
      hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
      hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
      hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd("brightnessctl set 5%+"),                          { locked = true, repeating = true })
      hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"),                          { locked = true, repeating = true })

      hl.bind("XF86AudioMute",    hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),   { locked = true })
      hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
      hl.bind("XF86AudioPlay",    hl.dsp.exec_cmd("playerctl play-pause"),                         { locked = true })
      hl.bind("XF86AudioNext",    hl.dsp.exec_cmd("playerctl next"),                               { locked = true })
      hl.bind("XF86AudioPrev",    hl.dsp.exec_cmd("playerctl previous"),                           { locked = true })
    '';
  };

  # hypridle is started from the autostart above but exits without a config file.
  # Lock after idle and before suspend (lid close / systemctl suspend).
  # REVIEW: add a dpms-off listener / idle suspend if wanted; the dispatcher syntax
  # for `hyprctl dispatch dpms` under the Lua config was not verified here.
  xdg.configFile."hypr/hypridle.conf".text = ''
    general {
      lock_cmd = pidof hyprlock || hyprlock
      before_sleep_cmd = loginctl lock-session
      ignore_dbus_inhibit = false
    }

    listener {
      timeout = 150
      on-timeout = brightnessctl -s set 10%
      on-resume = brightnessctl -r
    }

    listener {
      timeout = 300
      on-timeout = loginctl lock-session
    }
  '';

  programs.hyprlock = {
    enable = true;
    settings = {
      general = { disable_loading_bar = true; grace = 0; hide_cursor = true; };
      # Blurred, dimmed snapshot of the desktop; `color` is the fallback if the
      # screenshot fails. For a plain backdrop again, drop `path` and the blur keys.
      background = [
        {
          monitor = "";
          path = "screenshot";
          color = "rgba(43, 48, 59, 1.0)";
          blur_passes = 3;
          blur_size = 8;
          brightness = 0.6;
          vibrancy = 0.15;
        }
      ];
      label = [
        {
          monitor = "";
          text = "$TIME";
          font_family = "JetBrainsMono Nerd Font";
          font_size = 72;
          color = "rgb(236, 239, 244)";
          position = "0, 160";
          halign = "center";
          valign = "center";
        }
        {
          monitor = "";
          text = "cmd[update:60000] date +'%A, %d %B'";
          font_family = "JetBrainsMono Nerd Font";
          font_size = 18;
          color = "rgb(154, 165, 177)";
          position = "0, 80";
          halign = "center";
          valign = "center";
        }
      ];
      input-field = [
        {
          size = "280, 50";
          position = "0, -80";
          halign = "center";
          valign = "center";
          monitor = "";
          dots_center = true;
          dots_size = 0.25;
          dots_spacing = 0.3;
          fade_on_empty = false;
          rounding = 10;
          font_family = "JetBrainsMono Nerd Font";
          font_color = "rgb(236, 239, 244)";
          inner_color = "rgba(43, 48, 59, 0.85)";
          outer_color = "rgb(136, 192, 208)";
          check_color = "rgb(235, 203, 139)";
          fail_color = "rgb(191, 97, 106)";
          capslock_color = "rgb(235, 203, 139)";
          outline_thickness = 2;
          placeholder_text = "Unlock System...";
        }
      ];
    };
  };

  # Notifications: mako is D-Bus activated (Home Manager registers it), themed to
  # match waybar. Sits top-right under the bar, aligned with the window gaps.
  services.mako = {
    enable = true;
    settings = {
      font = "JetBrainsMono Nerd Font 11";
      anchor = "top-right";
      margin = "8,5";
      padding = "10,14";
      width = 360;
      border-size = 2;
      border-radius = 10;
      background-color = "#2b303bf2";
      text-color = "#eceff4";
      border-color = "#88c0d0";
      progress-color = "over #3b4252";
      icons = true;
      max-icon-size = 48;
      default-timeout = 6000;
      "urgency=low" = {
        border-color = "#64727d";
      };
      "urgency=critical" = {
        border-color = "#bf616a";
        default-timeout = 0;
      };
    };
  };
}

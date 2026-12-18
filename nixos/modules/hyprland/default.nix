{ config, pkgs, ... }:

{
  wayland.windowManager.hyprland = {
    enable = true;
    # Hyprland 0.57+ reads hyprland.lua; hyprland.conf is ignored.
    configType = "lua";

    # Home Manager adds the systemd session start/stop hooks automatically.
    extraConfig = ''
      -- Monitors
      hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

      -- Look and feel
      hl.config({
        general = {
          gaps_in  = 2,
          gaps_out = 5,
        },
      })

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
      background = [ { color = "rgba(17, 17, 27, 1.0)"; blur_passes = 5; } ];
      input-field = [
        {
          size = "250, 50";
          position = "0, -80";
          monitor = "";
          dots_center = true;
          fade_on_empty = false;
          font_color = "rgb(205, 214, 244)";
          inner_color = "rgb(30, 30, 46)";
          outer_color = "rgb(137, 180, 250)";
          outline_thickness = 0;
          placeholder_text = "Unlock System...";
        }
      ];
    };
  };
}

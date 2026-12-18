{ config, pkgs, ... }:

let
  terminal = "alacritty";

  cyclePower = pkgs.writeShellScript "cycle-power-profile" ''
    ppc=${pkgs.power-profiles-daemon}/bin/powerprofilesctl
    case "$($ppc get)" in
      performance) next=power-saver ;;
      power-saver) next=balanced ;;
      *)           next=performance ;;
    esac
    $ppc set "$next" || $ppc set balanced
  '';

  pctl = "${pkgs.playerctl}/bin/playerctl";

  # Percent, like a normal cava config. Raise if bars are too short, lower if they peg.
  cavaConf = pkgs.writeText "waybar-cava.conf" ''
    [general]
    autosens = 0
    sensitivity = 40
  '';

  mediaStatus = pkgs.writeShellScript "media-status" ''
    ${pctl} --follow status 2>/dev/null | while read -r s; do
      case "$s" in
        Playing) echo "󰏤" ;;
        *)       echo "󰐊" ;;
      esac
    done
  '';
in
{
  services.power-profiles-daemon.enable = true;
  # Battery reporting over D-Bus + a safe action (hybrid sleep) at critical charge.
  services.upower.enable = true;

  home-manager.users.rybro = { pkgs, ... }: {
    home.packages = with pkgs; [
      nerd-fonts.jetbrains-mono
      pwvucontrol
      playerctl
    ];
    fonts.fontconfig.enable = true;

    programs.waybar = {
      enable = true;
      systemd.enable = true;

      settings = [{
        layer = "top";
        position = "top";
        # 32 px fits a laptop panel; side margins line up with Hyprland gaps_out (5).
        height = 32;
        spacing = 6;
        margin-left = 5;
        margin-right = 5;

        modules-left = [ "hyprland/workspaces" "hyprland/submap" "pulseaudio" "group/media" ];
        modules-center = [ "hyprland/window" ];
        modules-right = [ "network" "cpu" "memory" "group/power" "clock" "tray" ];

        "group/media" = {
          orientation = "inherit";
          modules = [ "custom/prev" "custom/playpause" "custom/next" "cava" ];
        };

        "custom/prev" = {
          format = "󰒮";
          tooltip-format = "Left: previous · Right: back 10s";
          on-click = "${pctl} previous";
          on-click-right = "${pctl} position 10-";
        };

        "custom/playpause" = {
          exec = "${mediaStatus}";
          format = "{}";
          tooltip = false;
          on-click = "${pctl} play-pause";
        };

        "custom/next" = {
          format = "󰒭";
          tooltip-format = "Left: next · Right: forward 10s";
          on-click = "${pctl} next";
          on-click-right = "${pctl} position 10+";
        };

        cava = {
          method = "pipewire";
          source = "auto";
          framerate = 60;
          bars = 18;
          # waybar's own `sensitivity` key skips cava's /100 scaling (50 = 5000%),
          # so sensitivity/autosens live in a real cava config instead.
          cava_config = "${cavaConf}";
          lower_cutoff_freq = 50;
          higher_cutoff_freq = 10000;
          stereo = true;
          bar_delimiter = 0;
          noise_reduction = 0.88;
          input_delay = 2;
          format-icons = [ "▁" "▂" "▃" "▄" "▅" "▆" "▇" "█" ];
        };

        pulseaudio = {
          format = "{icon} {volume}%";
          format-muted = "󰖁 muted";
          format-icons.default = [ "󰕿" "󰖀" "󰕾" ];
          scroll-step = 5;
          tooltip-format = "{desc} · {volume}%";
          on-click = "pwvucontrol";
          on-click-right = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
        };

        network = {
          format-wifi = "󰤨 {essid}";
          format-ethernet = "󰈀 wired";
          format-disconnected = "󰤭 offline";
          tooltip-format = "{ifname} {ipaddr}";
          tooltip-format-wifi = "{essid} · {signalStrength}%\n{ifname} {ipaddr}";
          max-length = 24;
          on-click = "${terminal} --class nmtui -e nmtui";
        };

        cpu.format = " {usage}%";
        memory = {
          format = " {percentage}%";
          tooltip-format = "{used:0.1f} / {total:0.1f} GiB used";
        };

        # Long titles would collide with the side modules on a laptop-width bar.
        "hyprland/window" = {
          max-length = 48;
          separate-outputs = true;
        };

        "group/power" = {
          orientation = "inherit";
          modules = [ "battery" "power-profiles-daemon" ];
        };

        battery = {
          format = "{icon} {capacity}%";
          format-charging = "󰂄 {capacity}%";
          format-plugged = "󰚥 {capacity}%";
          format-full = "󰁹 full";
          format-icons = [ "󰁺" "󰁼" "󰁾" "󰂀" "󰁹" ];
          format-time = "{H}h {M}m";
          tooltip-format = "{timeTo} · {power:.1f} W\nClick: cycle power profile";
          interval = 30;
          states = { warning = 30; critical = 15; };
          on-click = "${cyclePower}";
        };

        power-profiles-daemon = {
          format = "{icon}";
          tooltip-format = "Profile: {profile}";
          format-icons = {
            default = "";
            performance = "";
            balanced = "";
            power-saver = "";
          };
        };

        clock = {
          timezone = "America/New_York";
          format = "󰥔 {:%H:%M}";
          format-alt = "󰃭 {:%Y-%m-%d}";
          tooltip-format = "{:%A, %B %d %Y}";
        };

        tray = {
          spacing = 8;
          icon-size = 16;
        };
      }];

      style = ''
        /* Palette shared with Hyprland borders, hyprlock and mako (modules/hyprland). */
        @define-color base     #2b303b;
        @define-color surface  #3b4252;
        @define-color overlay  #64727d;
        @define-color muted    #9aa5b1;
        @define-color text     #eceff4;
        @define-color accent   #88c0d0;
        @define-color good     #a3be8c;
        @define-color warning  #ebcb8b;
        @define-color critical #bf616a;

        * {
          font-family: "JetBrainsMono Nerd Font", monospace;
          font-size: 14px;
          border: none;
          min-height: 0;
        }

        window#waybar {
          background: transparent;
          color: @text;
        }

        #workspaces, #submap, #window, #media, #pulseaudio, #network,
        #cpu, #memory, #power, #clock, #tray {
          background-color: alpha(@base, 0.85);
          border: 1px solid alpha(@overlay, 0.5);
          border-radius: 10px;
          padding: 0 12px;
          margin: 4px 0;
        }

        /* Clickable pills: subtle lift on hover. */
        #pulseaudio:hover, #network:hover, #clock:hover {
          background-color: alpha(@surface, 0.95);
          border-color: alpha(@accent, 0.5);
        }

        #workspaces { padding: 0 4px; }
        #workspaces button {
          padding: 0 6px;
          color: @muted;
          background: transparent;
          border-radius: 8px;
          box-shadow: none;
          text-shadow: none;
        }
        #workspaces button:hover {
          background: alpha(@overlay, 0.4);
          color: @text;
        }
        #workspaces button.active {
          background-color: alpha(@overlay, 0.6);
          color: @accent;
        }
        #workspaces button.urgent { color: @critical; }

        #submap { color: @warning; border-color: alpha(@warning, 0.5); }

        window#waybar.empty #window { background: transparent; border: none; }

        /* Battery + power profile share one pill (#power). */
        #power { padding: 0 6px; }
        #battery, #power-profiles-daemon {
          padding: 0 6px;
          border-radius: 8px;
        }
        #battery:hover, #power-profiles-daemon:hover { background-color: alpha(@overlay, 0.4); }
        #battery.charging, #battery.plugged, #battery.full { color: @good; }
        #battery.warning:not(.charging)  { color: @warning; }
        #battery.critical:not(.charging) {
          color: @critical;
          animation-name: blink;
          animation-duration: 0.8s;
          animation-timing-function: steps(12);
          animation-iteration-count: infinite;
          animation-direction: alternate;
        }
        @keyframes blink {
          to { background-color: @critical; color: @base; }
        }
        #power-profiles-daemon.performance { color: @warning; }
        #power-profiles-daemon.power-saver { color: @good; }

        #pulseaudio.muted, #network.disconnected { color: @critical; }

        #media { padding: 0 6px; }
        #custom-prev, #custom-playpause, #custom-next {
          padding: 0 6px;
          border-radius: 8px;
        }
        #custom-prev:hover, #custom-playpause:hover, #custom-next:hover {
          background-color: alpha(@overlay, 0.6);
        }
        #cava { padding: 0 6px; color: @muted; }

        #tray > .needs-attention { background-color: alpha(@critical, 0.6); border-radius: 8px; }

        tooltip {
          background-color: alpha(@base, 0.95);
          border: 1px solid alpha(@accent, 0.6);
          border-radius: 10px;
        }
        tooltip label {
          color: @text;
          padding: 4px 6px;
        }
      '';
    };
  };
}

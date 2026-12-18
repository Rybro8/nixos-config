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
        height = 34;
        spacing = 6;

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
          on-click = "pwvucontrol";
          on-click-right = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle";
        };

        network = {
          format-wifi = "󰤨 {essid}";
          format-ethernet = "󰈀 wired";
          format-disconnected = "󰤭 offline";
          tooltip-format = "{ifname} {ipaddr}";
          on-click = "${terminal} --class nmtui -e nmtui";
        };

        cpu.format = " {usage}%";
        memory.format = " {percentage}%";

        "group/power" = {
          orientation = "inherit";
          modules = [ "battery" "power-profiles-daemon" ];
        };

        battery = {
          format = "{icon} {capacity}%";
          format-charging = "󰂄 {capacity}%";
          format-icons = [ "󰁺" "󰁼" "󰁾" "󰂀" "󰁹" ];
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

        tray.spacing = 8;
      }];

      style = ''
        * {
          font-family: "JetBrainsMono Nerd Font", monospace;
          font-size: 14px;
          border: none;
          min-height: 0;
        }

        window#waybar {
          background: transparent;
          color: #fdfdfd;
        }

        #workspaces, #submap, #window, #media, #pulseaudio, #network,
        #cpu, #memory, #power, #clock, #tray {
          background-color: rgba(43, 48, 59, 0.85);
          border: 1px solid rgba(100, 114, 125, 0.5);
          border-radius: 10px;
          padding: 0 12px;
          margin: 4px 0;
        }

        #workspaces { padding: 0 4px; }
        #workspaces button {
          padding: 0 6px;
          color: #9aa5b1;
          border-radius: 8px;
        }
        #workspaces button.active {
          background-color: rgba(100, 114, 125, 0.6);
          color: #fdfdfd;
        }

        window#waybar.empty #window { background: transparent; border: none; }

        #battery { padding-right: 6px; }
        #battery.warning  { color: #ebcb8b; }
        #battery.critical { color: #bf616a; }
        #pulseaudio.muted, #network.disconnected { color: #bf616a; }

        #media { padding: 0 6px; }
        #custom-prev, #custom-playpause, #custom-next {
          padding: 0 6px;
          border-radius: 8px;
        }
        #custom-prev:hover, #custom-playpause:hover, #custom-next:hover {
          background-color: rgba(100, 114, 125, 0.6);
        }
        #cava { padding: 0 6px; color: #9aa5b1; }
      '';
    };
  };
}

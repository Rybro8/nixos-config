{ config, pkgs, ... }:

{
  home.packages = with pkgs; [
    firefox
    thunar
    # fastfetch, waybar, cava: installed by programs.fastfetch / programs.waybar
    # (desktop/waybar.nix) / programs.cava below.
    burpsuite
    chromium
    hyprpaper
    hypridle # configured via xdg.configFile."hypr/hypridle.conf" (modules/hyprland)
    wl-clipboard
    cliphist
    rofi
    mako
    btop
    zed-editor
    vlc
    # waydroid: provided system-wide as waydroid-nftables (desktop/default.nix);
    # the plain package here shadowed it on PATH with the iptables variant.
    wineWow64Packages.stable
    winetricks
    protonup-qt
    bottles
    spotify
    claude-code
    thc-secure-delete
    obsidian
    kicad
    # Discord 1.0.171 dropped its legacy module loader; without localModulesRoot
    # in build_info.json it can't find discord_desktop_core and quits on launch.
    # Remove once nixpkgs fixes it upstream.
    (discord.override {
      unwrappedDiscord = discord.unwrappedDiscord.overrideAttrs (old: {
        nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ jq ];
        postInstall = (old.postInstall or "") + ''
          bi=$out/opt/Discord/resources/build_info.json
          jq --arg m "$out/opt/Discord/modules" '. + {localModulesRoot: $m}' "$bi" > bi.tmp
          mv bi.tmp "$bi"
        '';
      });
    })
  ];

  home.shellAliases = {
    shredder = "shred -u -z -n 3";
    secure-rm = "srm -v";
  };

  programs.fastfetch = {
    enable = true;
    settings = {
      general = {
        detectVersion = false;
      };
      logo = {
        padding = {
          right = 1;
        };
      };
      modules = [
        "title"
        "separator"
        "os"
        "host"
        "kernel"
        "uptime"
        {
          type = "packages";
          disabled = [ "nix" ];
        }
        "shell"
        "display"
        {
          type = "wm";
          format = "Hyprland";
        }
        "terminal"
        "cpu"
        "gpu"
        "memory"
        "break"
        "colors"
      ];
    };
  };

  programs.bash = {
    enable = true;
    initExtra = ''
      if [[ $- == *i* ]]; then
        fastfetch
      fi
    '';
  };

  programs.alacritty = {
    enable = true;
    settings = {
      window = { opacity = 1; padding = { x = 0; y = 0; }; };
      font = {
        normal = { family = "monospace"; style = "Regular"; };
        size = 11.0;
      };
    };
  };
  programs.cava.enable = true;
}

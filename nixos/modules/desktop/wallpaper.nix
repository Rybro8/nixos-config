{ config, pkgs, lib, ... }:

let
  # Random wallpaper selection with explicit PATH dependencies
  wallselect = pkgs.writeShellScriptBin "wallselect" ''
    export PATH="${pkgs.coreutils}/bin:${pkgs.findutils}/bin:$PATH"

    WP_DIR="$HOME/Pictures/Wallpapers"

    mkdir -p "$WP_DIR"

    if [ -z "$(ls -A "$WP_DIR")" ]; then
      echo "Wallpaper directory is empty. Put your wallpapers in $WP_DIR"
      exit 1
    fi

    # Pick a random image
    RANDOM_WP=$(find "$WP_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \) | shuf -n 1)

    if [ -z "$RANDOM_WP" ]; then
      echo "No jpg/jpeg/png/webp images found in $WP_DIR"
      exit 1
    fi

    # Wait up to 5 seconds for the daemon socket to be ready before sending the image
    for i in {1..10}; do
      if ${pkgs.awww}/bin/awww query >/dev/null 2>&1; then
        break
      fi
      sleep 0.5
    done

    # Set the wallpaper
    ${pkgs.awww}/bin/awww img "$RANDOM_WP" \
      --transition-type random \
      --transition-fps 60 \
      --transition-step 2
  '';
in
{
  environment.systemPackages = [
    pkgs.awww
    wallselect
  ];

}

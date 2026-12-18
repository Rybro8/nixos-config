{ config, pkgs, lib, ... }:

# Thunar archive support: right-click Extract / Compress actions backed by
# unar (extracts basically everything, incl. rar/7z/iso) and 7zz + tar (create).
let
  archiveTool = pkgs.writeShellApplication {
    name = "thunar-archive";
    runtimeInputs = with pkgs; [ unar _7zz gnutar zstd xz gzip bzip2 zenity libnotify coreutils gnugrep gnused ];
    text = ''
      title="Archive"
      mode="''${1:-}"; shift || true
      [ $# -gt 0 ] || { echo "usage: thunar-archive <mode> FILE..." >&2; exit 1; }

      notify() { notify-send -a "$title" -i package-x-generic "$@" || true; }
      fail()   { zenity --error --title="$title" --width=420 --text="$1" || true; }

      # Run a command behind a pulsing progress dialog; Cancel kills it.
      # Output is kept in $LOG for error reporting.
      LOG=$(mktemp); trap 'rm -f "$LOG"' EXIT
      run() {
        local text=$1; shift
        "$@" </dev/null >"$LOG" 2>&1 &
        local pid=$!
        ( while kill -0 "$pid" 2>/dev/null; do echo "# $text"; sleep 0.4; done; echo 100 ) \
          | zenity --progress --pulsate --auto-close --title="$title" --width=420 --text="$text" \
          || kill "$pid" 2>/dev/null || true
        wait "$pid"
      }

      # foo.tar.gz -> foo, bar.zip -> bar
      stem() {
        local b; b=$(basename -- "$1")
        case "$b" in
          *.tar.gz|*.tar.xz|*.tar.bz2|*.tar.zst|*.tar.lz) echo "''${b%.*.*}" ;;
          *.*) echo "''${b%.*}" ;;
          *) echo "$b" ;;
        esac
      }

      # path that doesn't exist yet: "name.zip", "name (2).zip", ...
      unique() {
        local base=$1 ext=$2 n=2 out="$1$2"
        while [ -e "$out" ]; do out="$base ($n)$ext"; n=$((n + 1)); done
        echo "$out"
      }

      # extract ARCHIVE DEST [extra unar flags]; prompts for a password if needed
      extract_one() {
        local f=$1 dest=$2; shift 2
        local name; name=$(basename -- "$f")
        case "''${name,,}" in
          *.tar.zst|*.tzst) extract_tar_zst "$f" "$dest" "$@"; return ;;
          *.zst)
            if run "Extracting $name…" zstd -q -d -o "$(unique "$dest/$(stem "$f")" "")" -- "$f"; then return 0; fi
            fail "Could not extract <b>$name</b>"; return 1 ;;
        esac
        # REVIEW: confirm unar's option parser accepts `--` (else it's taken as a filename)
        if run "Extracting $name…" unar -q -r -o "$dest" "$@" -- "$f"; then
          return 0
        fi
        if grep -qiE 'password|encrypt' "$LOG"; then
          local pw
          pw=$(zenity --password --title="Password for $name") || return 1
          if run "Extracting $name…" unar -q -r -o "$dest" -p "$pw" "$@" -- "$f"; then
            return 0
          fi
        fi
        fail "Could not extract <b>$name</b>\n\n<tt>$(tail -n 8 "$LOG" | sed 's/&/\&amp;/g; s/</\&lt;/g')</tt>"
        return 1
      }

      # unar can't read zstd: same "smart folder" behaviour, done with tar.
      # A single top-level entry goes straight into DEST, otherwise DEST/<stem>
      # (-d forces the folder).
      extract_tar_zst() {
        local f=$1 dest=$2 force=''${3:-} name; name=$(basename -- "$f")
        local tops; tops=$(tar -I zstd -tf "$f" | cut -d/ -f1 | sort -u | wc -l)
        if [ "$force" = -d ] || [ "$tops" -ne 1 ]; then
          dest=$(unique "$dest/$(stem "$f")" ""); mkdir -p -- "$dest"
        fi
        if run "Extracting $name…" tar -I zstd -xf "$f" -C "$dest" --skip-old-files; then return 0; fi
        fail "Could not extract <b>$name</b>\n\n<tt>$(tail -n 8 "$LOG" | sed 's/&/\&amp;/g; s/</\&lt;/g')</tt>"
        return 1
      }

      extract() {
        local ok=0 bad=0 dest_override=''${1:-} flags=''${2:-}; shift 2
        for f in "$@"; do
          local dest=''${dest_override:-$(dirname -- "$f")}
          # shellcheck disable=SC2086
          if extract_one "$f" "$dest" $flags; then ok=$((ok + 1)); else bad=$((bad + 1)); fi
        done
        [ "$ok" -gt 0 ] && notify "Extracted $ok archive(s)" "$( [ "$bad" -gt 0 ] && echo "$bad failed" || echo "into ''${dest_override:-the current folder}")"
        [ "$bad" -eq 0 ]
      }

      # compress FORMAT LEVEL(fast|normal|max) PASSWORD SPLIT NAME FILE...
      compress() {
        local fmt=$1 level=$2 pw=$3 split=$4 name=$5; shift 5
        local dir; dir=$(dirname -- "$1")
        cd -- "$dir"
        local items=()
        for f in "$@"; do items+=("$(basename -- "$f")"); done

        local out; out=$(unique "$name" ".$fmt")
        local mx=5 zl=9 xl=6 gl=6
        case "$level" in
          fast) mx=1 zl=3 xl=1 gl=1 ;;
          max)  mx=9 zl=19 xl=9 gl=9 ;;
        esac

        local cmd=()
        case "$fmt" in
          zip|7z)
            cmd=(7zz a -y -t"$fmt" -mx="$mx")
            if [ -n "$pw" ]; then
              cmd+=(-p"$pw")
              if [ "$fmt" = 7z ]; then cmd+=(-mhe=on); else cmd+=(-mem=AES256); fi
            fi
            [ -n "$split" ] && cmd+=(-v"$split")
            cmd+=(-- "$out" "''${items[@]}") ;;
          tar)     cmd=(tar -cf "$out" -- "''${items[@]}") ;;
          tar.gz)  cmd=(tar -I "gzip -$gl" -cf "$out" -- "''${items[@]}") ;;
          tar.xz)  cmd=(tar -I "xz -T0 -$xl" -cf "$out" -- "''${items[@]}") ;;
          tar.zst) cmd=(tar -I "zstd -T0 -$zl" -cf "$out" -- "''${items[@]}") ;;
          *) fail "Unknown format: $fmt"; return 1 ;;
        esac
        if [ -n "$pw" ] && [[ "$fmt" == tar* ]]; then
          notify "Password ignored" "tar formats don't support encryption — use 7z or zip"
        fi

        if run "Creating $out…" "''${cmd[@]}"; then
          notify "Created $out" "$(du -sh -- "$out"* 2>/dev/null | tail -n1 | cut -f1) in $dir"
        else
          rm -f -- "$out"
          fail "Compression failed\n\n<tt>$(tail -n 8 "$LOG" | sed 's/&/\&amp;/g; s/</\&lt;/g')</tt>"
          return 1
        fi
      }

      default_name() {
        if [ $# -eq 1 ]; then
          if [ -d "$1" ]; then basename -- "$1"; else stem "$1"; fi
        else
          basename -- "$(dirname -- "$1")"
        fi
      }

      case "$mode" in
        extract-here)   extract "" "" "$@" ;;
        extract-folder) extract "" "-d" "$@" ;;
        extract-to)
          dest=$(zenity --file-selection --directory --title="Extract to…" --filename="$(dirname -- "$1")/") || exit 0
          extract "$dest" "" "$@" ;;

        zip)     compress zip normal "" "" "$(default_name "$@")" "$@" ;;
        tar.zst) compress tar.zst normal "" "" "$(default_name "$@")" "$@" ;;
        dialog)
          sep=$'\x1f'
          form=$(zenity --forms --title="Create archive" --text="Compress $# item(s)" --separator="$sep" \
            --add-entry="Name (no extension)" \
            --add-combo="Format" --combo-values="7z|zip|tar.zst|tar.xz|tar.gz|tar" \
            --add-combo="Compression" --combo-values="normal|fast|max" \
            --add-password="Password (7z/zip only, optional)" \
            --add-combo="Split into volumes (7z/zip)" --combo-values="no|100m|700m|1g|4g") || exit 0
          IFS="$sep" read -r name fmt level pw split <<<"$form"
          [ "$split" = no ] && split=""
          compress "''${fmt:-7z}" "''${level:-normal}" "$pw" "$split" "''${name:-$(default_name "$@")}" "$@" ;;

        list)
          for f in "$@"; do
            case "''${f,,}" in
              *.tar.zst|*.tzst) tar -I zstd -tvf "$f" ;;
              *) lsar -l -- "$f" ;;
            esac 2>&1 | zenity --text-info --title="Contents of $(basename -- "$f")" \
              --width=900 --height=600 --font="monospace 10" || true
          done ;;
        test)
          for f in "$@"; do
            n=$(basename -- "$f")
            case "''${n,,}" in *.zst|*.tzst) t=(zstd -t -- "$f") ;; *) t=(lsar -t -- "$f") ;; esac
            if run "Testing $n…" "''${t[@]}"; then
              notify "$n is OK" "All files passed the integrity check"
            else
              fail "<b>$n</b> failed the integrity check\n\n<tt>$(tail -n 8 "$LOG" | sed 's/&/\&amp;/g; s/</\&lt;/g')</tt>"
            fi
          done ;;
        *) echo "unknown mode: $mode" >&2; exit 1 ;;
      esac
    '';
  };

  bin = "${archiveTool}/bin/thunar-archive";

  archivePatterns = lib.concatStringsSep ";" (lib.concatMap (e: [ "*.${e}" "*.${lib.toUpper e}" ]) [
    "zip" "rar" "7z" "tar" "tar.gz" "tgz" "tar.bz2" "tbz2" "tar.xz" "txz" "tar.zst" "tzst"
    "tar.lz" "gz" "bz2" "xz" "zst" "lz" "lzma" "z" "iso" "cab" "lzh" "lha" "arj" "cpio"
    "rpm" "deb" "jar" "apk" "cbz" "cbr" "cb7" "001" "msi" "wim" "dmg"
  ]);

  allFiles = "<directories/><audio-files/><image-files/><other-files/><text-files/><video-files/>";

  action = { id, name, icon, cmd, submenu ? "Archive", patterns ? "*", match ? "<other-files/>" }: ''
    <action>
    	<icon>${icon}</icon>
    	<name>${name}</name>
    	<submenu>${submenu}</submenu>
    	<unique-id>${id}</unique-id>
    	<command>${cmd}</command>
    	<description>${name}</description>
    	<range></range>
    	<patterns>${patterns}</patterns>
    	${match}
    </action>
  '';
in
{
  home.packages = [ archiveTool pkgs.xarchiver pkgs.unar pkgs._7zz ];

  # Thunar rewrites this file if you edit actions in its GUI; force replaces the
  # hand-made one on first switch. Edit actions here instead.
  xdg.configFile."Thunar/uca.xml" = {
    force = true;
    text = ''
      <?xml version="1.0" encoding="UTF-8"?>
      <actions>
      ${action { id = "open-terminal"; name = "Open Terminal Here"; icon = "utilities-terminal"; submenu = "";
                 cmd = "alacritty --working-directory %f"; match = "<directories/>"; }}
      ${action { id = "archive-extract-here"; name = "Extract Here"; icon = "extract-archive";
                 cmd = "${bin} extract-here %F"; patterns = archivePatterns; }}
      ${action { id = "archive-extract-folder"; name = "Extract to Own Folder"; icon = "folder-download";
                 cmd = "${bin} extract-folder %F"; patterns = archivePatterns; }}
      ${action { id = "archive-extract-to"; name = "Extract To…"; icon = "document-open-folder";
                 cmd = "${bin} extract-to %F"; patterns = archivePatterns; }}
      ${action { id = "archive-list"; name = "List Contents"; icon = "view-list-details";
                 cmd = "${bin} list %F"; patterns = archivePatterns; }}
      ${action { id = "archive-test"; name = "Test Integrity"; icon = "dialog-ok";
                 cmd = "${bin} test %F"; patterns = archivePatterns; }}
      ${action { id = "archive-compress-dialog"; name = "Compress…"; icon = "package-x-generic";
                 cmd = "${bin} dialog %F"; match = allFiles; }}
      ${action { id = "archive-compress-zip"; name = "Compress to .zip"; icon = "package-x-generic";
                 cmd = "${bin} zip %F"; match = allFiles; }}
      ${action { id = "archive-compress-zst"; name = "Compress to .tar.zst"; icon = "package-x-generic";
                 cmd = "${bin} tar.zst %F"; match = allFiles; }}
      </actions>
    '';
  };
}

{
  description = "Rob Fighting — Godot 4.8 development and Linux builds";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      linux = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forSystems =
        systems: f:
        nixpkgs.lib.genAttrs systems (
          system:
          let
            pkgs = nixpkgs.legacyPackages.${system};
            godot = pkgs.godot_4_8;
            # Godot needs a writable project for imports and a home for editor state.
            runInProject =
              name: script:
              pkgs.runCommand name { nativeBuildInputs = [ godot ]; } ''
                export HOME="$TMPDIR"
                export FONTCONFIG_FILE="${pkgs.fontconfig.out}/etc/fonts/fonts.conf"
                cp -r ${./.} project
                chmod -R u+w project
                cd project
                ${script}
              '';
          in
          f { inherit pkgs godot runInProject; }
        );
    in
    {
      devShells = forSystems (linux ++ [ "aarch64-darwin" ]) (
        { pkgs, godot, ... }:
        {
          # tools/release.py uses the pinned editor and an independently verified
          # official template archive, never the store-linked Linux template.
          default = pkgs.mkShellNoCC { packages = [ godot pkgs.python3 ]; };
        }
      );

      checks = forSystems linux (
        { runInProject, ... }:
        {
          gameplay = runInProject "rob-fighting-tests" ''
            sh tests/run.sh
            touch "$out"
          '';
        }
      );

      packages = forSystems linux (
        {
          pkgs,
          godot,
          runInProject,
        }:
        {
          default = runInProject "rob-fighting" ''
            # Use the matching native release template without installing it in the editor.
            cat > export_presets.cfg <<'EOF'
            [preset.0]
            name="Linux"
            platform="Linux"
            export_filter="all_resources"
            include_filter=""
            exclude_filter="tests/*,tools/*"

            [preset.0.options]
            binary_format/architecture="${pkgs.stdenv.hostPlatform.linuxArch}"
            custom_template/release="${pkgs.lib.getExe godot.export-template}"
            EOF

            mkdir -p "$out/bin" "$out/libexec"
            # Godot can log errors even when it exits successfully.
            set -o pipefail
            godot --headless --editor --path . --quit 2>&1 | tee "$TMPDIR/import.log"
            godot --headless --export-release Linux "$out/libexec/rob-fighting" 2>&1 | tee "$TMPDIR/export.log"
            ln -s ../libexec/rob-fighting "$out/bin/rob-fighting"
            cd "$TMPDIR"
            "$out/bin/rob-fighting" --headless --verbose --quit-after 45 2>&1 | tee smoke.log
            if grep -q 'ERROR:' import.log export.log smoke.log; then exit 1; fi
            grep -F "Completed load for: 'res://core/main_menu.tscn'" smoke.log
          '';
        }
      );
    };
}

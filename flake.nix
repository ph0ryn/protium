# Dev shells for the macOS build scripts. Each shell is named after the build it is for:
#
#   nix develop .#wine            macos/build-wine.sh
#   nix develop .#mesa            macos/build-mesa.sh
#   nix develop .#dxmt            macos/build-dxmt.sh
#   nix develop .#fex             macos/build-fex.sh
#   nix develop .#vkd3d-proton    macos/build-vkd3d-proton.sh
#   nix develop .#vulkan          macos/build-vulkan.sh
#   nix develop .#gstreamer       macos/build-gstreamer.sh
#   nix develop .#llvm15          macos/build-llvm15.sh
#   nix develop .#steam-bridge    macos/build-steam-bridge.sh
#   nix develop .#bundle          macos/bundle-wine.sh
#   nix develop .#release         macos/make-release.sh
#
# Nix supplies the host tools that a script looks up in PATH. Homebrew supplies the libraries
# the scripts name; when it is installed, each shell puts it on PATH and PKG_CONFIG_PATH, so the
# scripts' own brew lookups work unchanged. Xcode and llvm-mingw stay outside Nix too.
{
  description = "Protium macOS build dev shells";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { nixpkgs, ... }:
    let
      systems = [ "aarch64-darwin" ];

      mkDevShell =
        pkgs:
        {
          name,
          build,
          packages,
          external,
        }:
        let
          shellPackages = packages pkgs;
        in
        pkgs.mkShellNoCC {
          inherit name;
          packages = shellPackages;
          shellHook = ''
            unset MACOSX_DEPLOYMENT_TARGET

            # Homebrew is not in a fixed place: find the prefix only when it is there. The
            # scripts call brew themselves and their pkg-config files live under it.
            brew=
            for prefix in "''${HOMEBREW_PREFIX:-}" /opt/homebrew /usr/local; do
              if [ -n "$prefix" ] && [ -x "$prefix/bin/brew" ]; then
                brew=$prefix
                break
              fi
            done

            export PATH=${pkgs.lib.makeBinPath shellPackages}''${brew:+:$brew/bin:$brew/sbin}:/usr/bin:/bin:/usr/sbin:/sbin
            if [ -n "$brew" ]; then
              export PKG_CONFIG_PATH="$brew/lib/pkgconfig:$brew/share/pkgconfig''${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"
            fi
            export PROTIUM_DEVSHELL=${pkgs.lib.escapeShellArg name}

            # xcrun without --sdk can pick a CommandLineTools SDK that is not there; point
            # SDKROOT at the macOS SDK Xcode selects, unless the caller set one.
            if [ -z "''${SDKROOT:-}" ] && sdkroot=$(/usr/bin/xcrun --sdk macosx --show-sdk-path 2>/dev/null); then
              export SDKROOT="$sdkroot"
            fi

            echo "protium devshell: ${name} (${build})" >&2
            echo "  outside Nix: ${external}" >&2
          '';
        };

      cmakeTools = p: [
        p.cmake
        p.git
        p.ninja
        p.python3
      ];
    in
    {
      devShells = nixpkgs.lib.genAttrs systems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          shell = mkDevShell pkgs;
        in
        {
          default = shell {
            name = "default";
            build = "targets: wine mesa dxmt fex vkd3d-proton vulkan gstreamer llvm15 steam-bridge bundle release";
            packages = p: [ p.git ];
            external = "choose one with nix develop .#<target>";
          };

          wine = shell {
            name = "wine";
            build = "macos/build-wine.sh";
            packages = p: [
              p.autoconf
              p.automake
              p.git
              p.gnumake
              p.libtool
              p.pkg-config
              p.python3
            ];
            external = "Xcode CLT, Homebrew bison + gnutls + libgcrypt + freetype + sdl2-compat, llvm-mingw in TOOLCHAIN_DIR";
          };

          mesa = shell {
            name = "mesa";
            build = "macos/build-mesa.sh";
            packages = p: [ p.git p.ninja p.pkg-config ];
            external = "Xcode CLT, Homebrew llvm + spirv-llvm-translator + spirv-tools + bison + python";
          };

          dxmt = shell {
            name = "dxmt";
            build = "macos/build-dxmt.sh";
            packages = p: cmakeTools p ++ [ p.xxd ];
            external = "Xcode CLT, llvm-mingw in TOOLCHAIN_DIR, a Wine build tree, LLVM 15";
          };

          fex = shell {
            name = "fex";
            build = "macos/build-fex.sh";
            packages = cmakeTools;
            external = "Xcode CLT, llvm-mingw in TOOLCHAIN_DIR";
          };

          "vkd3d-proton" = shell {
            name = "vkd3d-proton";
            build = "macos/build-vkd3d-proton.sh";
            packages = p: [ p.git p.glslang p.ninja p.python3 ];
            external = "Xcode CLT, llvm-mingw in TOOLCHAIN_DIR, a Wine build tree";
          };

          vulkan = shell {
            name = "vulkan";
            build = "macos/build-vulkan.sh";
            packages = cmakeTools;
            external = "Xcode CLT";
          };

          gstreamer = shell {
            name = "gstreamer";
            build = "macos/build-gstreamer.sh";
            packages = p: [
              p.bison
              p.flex
              p.git
              p.gnumake
              p.ninja
              p.pkg-config
              p.python3
            ];
            external = "Xcode CLT, Homebrew glib + libogg + libvorbis + opus + theora + libvpx + mpg123";
          };

          llvm15 = shell {
            name = "llvm15";
            build = "macos/build-llvm15.sh";
            packages = cmakeTools;
            external = "Xcode CLT (Apple clang)";
          };

          "steam-bridge" = shell {
            name = "steam-bridge";
            build = "macos/build-steam-bridge.sh";
            packages = p: [ p.gnumake ];
            external = "Xcode CLT, llvm-mingw in TOOLCHAIN_DIR, a Wine build tree";
          };

          bundle = shell {
            name = "bundle";
            build = "macos/bundle-wine.sh";
            packages = p: [ p.gnumake ];
            external = "Xcode CLT, Homebrew host dylibs, a provisioning profile, and the built components";
          };

          release = shell {
            name = "release";
            build = "macos/make-release.sh";
            packages = p: [ p.git p.python3 ];
            external = "Xcode CLT, a Developer ID identity, and a notarytool profile";
          };
        }
      );
    };
}

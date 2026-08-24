{
  description = "Reproducible Linux native library build for cs_wownero";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    monero-c = {
      url = "git+https://github.com/MrCyjaneK/monero_c?rev=07f7a7f80735130ebfa5842ddee5139076408c0d";
      flake = false;
    };
    wownero = {
      url = "tarball+https://codeberg.org/wownero/wownero/archive/3e302be710f4e6b4f58642989c8e47711362fa56.tar.gz";
      flake = false;
    };
    wownero-seed = { url = "github:MrCyjaneK/wownero-seed/4a4e5b6c54c1710aa185cb0838b087238cbfc9a2"; flake = false; };
    miniupnp = { url = "github:miniupnp/miniupnp/544e6fcc73c5ad9af48a8985c94f0f1d742ef2e0"; flake = false; };
    rapidjson = { url = "github:Tencent/rapidjson/129d19ba7f496df5e33658527a7158c79b99c21c"; flake = false; };
    supercop = { url = "github:monero-project/supercop/633500ad8c8759995049ccd022107d1fa8a1bbc9"; flake = false; };
    randomwow = {
      url = "git+https://github.com/MrCyjaneK/randomwow?rev=6f30d4b924fecb231e5b683915cc75d18b3b5866";
      flake = false;
    };
    bc-ur = {
      url = "git+https://github.com/MrCyjaneK/bc-ur?rev=d82e7c753e710b8000706dc3383b498438795208";
      flake = false;
    };
    polyseed = {
      url = "git+https://github.com/tevador/polyseed?rev=bd79f5014c331273357277ed8a3d756fb61b9fa1";
      flake = false;
    };
    utf8proc = {
      url = "git+https://github.com/JuliaStrings/utf8proc?rev=3de4596fbe28956855df2ecb3c11c0bbc3535838";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, monero-c, wownero, wownero-seed, miniupnp, rapidjson, supercop, randomwow, bc-ur, polyseed, utf8proc }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
    in {
      packages = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
          hostAbi = if system == "x86_64-linux"
            then "x86_64-linux-gnu"
            else "aarch64-linux-gnu";
        in {
          cs-wownero = pkgs.stdenv.mkDerivation {
            pname = "cs-wownero-native";
            version = "2.0.0";
            src = monero-c;

            nativeBuildInputs = [ pkgs.cmake pkgs.gitMinimal pkgs.pkg-config ];
            buildInputs = [
              pkgs.boost186
              pkgs.libsodium
              pkgs.openssl
              pkgs.readline
              pkgs.unbound
              pkgs.zeromq
            ];

            postPatch = ''
              chmod -R u+w .
              rm -rf wownero
              cp -a ${wownero} wownero
              chmod -R u+w wownero
              git -C wownero init -q
              for patchFile in ${monero-c}/patches/wownero/*.patch; do
                git -C wownero apply --whitespace=nowarn \
                  --exclude=.gitmodules \
                  --exclude=external/randomwow \
                  --exclude=external/bc-ur \
                  --exclude=external/polyseed \
                  --exclude=external/utf8proc \
                  "$patchFile"
              done

              rm -rf wownero/external/{miniupnp,rapidjson,supercop,randomwow,bc-ur,polyseed,utf8proc}
              cp -a ${miniupnp} wownero/external/miniupnp
              cp -a ${rapidjson} wownero/external/rapidjson
              cp -a ${supercop} wownero/external/supercop
              cp -a ${randomwow} wownero/external/randomwow
              cp -a ${bc-ur} wownero/external/bc-ur
              cp -a ${polyseed} wownero/external/polyseed
              cp -a ${utf8proc} wownero/external/utf8proc

              # The final wallet C API is shared, but its bundled polyseed
              # dependency must be linked statically so no sandbox RPATH is
              # retained in the deliverable.
              substituteInPlace wownero/external/polyseed/CMakeLists.txt \
                --replace-fail 'if (STATIC)' 'if (TRUE)'

              rm -rf wownero_libwallet2_api_c/wownero-seed
              cp -a ${wownero-seed} wownero_libwallet2_api_c/wownero-seed

              git apply --whitespace=nowarn ${./patches/fix-wownero-av.patch}
              git -C wownero apply --whitespace=nowarn \
                ${./patches/device_io_dummy-condition-variables.patch}
            '';

            cmakeFlags = [
              "-DHOST_ABI=${hostAbi}"
              "-DARCH=default"
              "-DMONERO_FLAVOR=wownero"
              "-DMANUAL_SUBMODULES=ON"
              "-DUSE_DEVICE_TREZOR=OFF"
              "-DBUILD_GUI_DEPS=ON"
              "-DBUILD_TESTS=OFF"
              "-DBUILD_DOCUMENTATION=OFF"
              "-DReadline_ROOT_DIR=${pkgs.readline.dev}"
            ];
            cmakeDir = "../wownero_libwallet2_api_c";

            env = {
              SOURCE_DATE_EPOCH = "1";
              NIX_CFLAGS_COMPILE = "-ffile-prefix-map=/build/source=. -fdebug-prefix-map=/build/source=.";
              NIX_LDFLAGS = "--build-id=none";
            };

            installPhase = ''
              runHook preInstall
              install -Dm755 libwallet2_api_c.so "$out/lib/libwownero_libwallet2_api_c.so"
              install -Dm644 ../wownero_libwallet2_api_c/src/main/cpp/wallet2_api_c.h \
                "$out/include/wallet2_api_c.h"
              runHook postInstall
            '';

            doCheck = false;
          };

          default = self.packages.${system}.cs-wownero;
        });

      checks = forAllSystems (system: {
        inherit (self.packages.${system}) cs-wownero;
      });
    };
}

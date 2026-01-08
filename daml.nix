{
  lib,
  stdenv,
  autoPatchelfHook,
  zlib,
  glibc,
  curl,
  unzip,
  cacert,
}:

let
  sources = builtins.fromJSON (builtins.readFile ./daml-sources.json);
  # Map nix system to dpm platform naming
  platformMap = {
    #"x86_64-darwin" = "darwin-amd64";
    #"aarch64-darwin" = "darwin-arm64";
    "x86_64-linux" = "linux";
    #"aarch64-linux" = "linux-arm64";
  };
  platform =
    platformMap.${stdenv.hostPlatform.system}
      or (throw "Unsupported platform: ${stdenv.hostPlatform.system}");
  hash = sources.hashes.${platform};

  tarball = "daml-sdk-${sources.subversion}-${platform}.tar.gz";
  url = "https://github.com/digital-asset/daml/releases/download/v${sources.version}/${tarball}";
in
stdenv.mkDerivation rec {
  pname = "daml";
  version = sources.subversion;

  src = builtins.fetchurl {
    inherit url;
    sha256 = hash;
    name = tarball;
  };

  nativeBuildInputs = lib.optionals stdenv.isLinux [ autoPatchelfHook ];
  buildInputs =
    lib.optionals stdenv.isLinux [
      zlib
      glibc
      stdenv.cc.cc.lib
    ]
    ++ [
      curl
      unzip
      cacert
    ];

  dontUnpack = true;

  installPhase = ''
        runHook preInstall
        mkdir -p $out/bin $out/share/daml

        # Copy the SDK tarball into the package, to be used by the wrapper at runtime
        cp $src $out/share/daml/sdk.tar.gz

        # Create the first-run installer wrapper
        cat > $out/bin/daml <<EOF
    #!${stdenv.shell}
    set -e

    DAML_SDK_VERSION="${version}"
    SDK_TARBALL_PATH="$out/share/daml/sdk.tar.gz"
    DAML_SDK_DIR="\$HOME/.daml/sdk/\$DAML_SDK_VERSION"
    DAML_BIN_DIR="\$HOME/.daml/bin"

    # If the SDK is not installed in the user's home, install it now.
    if [ ! -d "\$DAML_SDK_DIR" ]; then
      echo "DAML: Performing first-time setup for SDK version \$DAML_SDK_VERSION..."
      mkdir -p "\$DAML_SDK_DIR"
      tar -xzf "\$SDK_TARBALL_PATH" -C "\$DAML_SDK_DIR" --strip-components=1

      # Create symlinks to activate the new SDK
      mkdir -p "\$DAML_BIN_DIR"
      ln -sf "\$DAML_SDK_DIR/daml/daml" "\$DAML_BIN_DIR/daml"
      ln -sf "\$DAML_SDK_DIR/damlc/damlc" "\$DAML_BIN_DIR/damlc"
      ln -sf "\$DAML_SDK_DIR/daml-helper/daml-helper" "\$DAML_BIN_DIR/daml-helper"
      ln -sf "\$DAML_SDK_DIR/daml2js/daml2js" "\$DAML_BIN_DIR/daml2js"
      echo "DAML: Setup complete. The daml command is now available."
    fi

    # Execute the real daml executable from the installation in the home directory
    exec "\$DAML_BIN_DIR/daml" "\$@"
    EOF

        chmod +x $out/bin/daml
        runHook postInstall
  '';

  # Skip fixup phase on Darwin to avoid code signing issues
  dontFixup = stdenv.isDarwin;

  meta = with lib; {
    description = "DAML Assistant - CLI tool for DAML SDK";
    homepage = "https://docs.digitalasset.com/build/3.3/component-howtos/smart-contracts/assistant.html";
    license = licenses.asl20;
    platforms = builtins.attrNames platformMap;
    mainProgram = "daml";
  };
}

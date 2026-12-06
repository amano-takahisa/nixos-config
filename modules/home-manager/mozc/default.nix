{
  config,
  lib,
  pkgs,
  ...
}:

let
  python = pkgs.python3.withPackages (ps: [ ps.protobuf ]);
  mozcConfigProto =
    pkgs.runCommand "mozc-config-proto"
      {
        nativeBuildInputs = [ pkgs.protobuf ];
      }
      ''
        mkdir -p "$out"
        protoc -I ${pkgs.mozc.src}/src --python_out="$out" protocol/config.proto
      '';
in
{
  home.activation.applyMozcKeymap = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    run env PYTHONPATH=${mozcConfigProto} ${python}/bin/python3 ${./apply-keymap.py} \
      ${../../system/input/mozc_keymap.txt} \
      ${lib.escapeShellArgs [
        config.home.homeDirectory
        config.xdg.configHome
      ]}
  '';
}

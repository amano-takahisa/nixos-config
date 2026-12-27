{ pkgs, ... }:

{
  home.packages = [
    # devenv 2.4.0's Nix 2.35 fork still uses the libgit2 1.x status API.
    (pkgs.devenv.override {
      nixVersions = pkgs.nixVersions // {
        nixComponents_git = pkgs.nixVersions.nixComponents_git.overrideScope (
          _: _: {
            inherit (pkgs) libgit2;
          }
        );
      };
    })
  ];
}

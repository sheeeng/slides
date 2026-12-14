{
  description = "Demo container image for the Reproducible Container Builds talk.";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";

  outputs =
    { self, nixpkgs }:
    let
      system = "x86_64-linux";
      pkgs = nixpkgs.legacyPackages.${system};
    in
    {
      packages.${system} = {
        image = pkgs.dockerTools.buildLayeredImage {
          name = "hello-nix";
          tag = "demo";
          contents = [ pkgs.hello ];
          config.Cmd = [ "${pkgs.hello}/bin/hello" ];
        };
        default = self.packages.${system}.image;
      };
    };
}

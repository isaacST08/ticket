self: {
  config,
  lib,
  pkgs,
  ...
} @ s:
import ./hm-module.nix (
  s
  // {
    pkgs =
      pkgs
      // {
        ticket = self.packages.${pkgs.stdenv.system}.ticket;
      };
  }
)

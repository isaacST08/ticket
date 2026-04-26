{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib.modules) mkIf;
  inherit (lib.options) mkEnableOption mkOption mkPackageOption;

  cfg = config.programs.ticket;

  tomlFormat = pkgs.formats.toml {};
in {
  meta.maintainers = with lib.maintainers; [isaacST08];

  options.programs.ticket = {
    enable = mkEnableOption "ticket";
    package = mkPackageOption pkgs "ticket" {};

    settings = mkOption {
      inherit (tomlFormat) type;
      description = ''
        Configuration options.
      '';
      default = {};
      example = {
        ip_addr = "192.168.0.123";
        port = 9100;
        width = 576;
      };
    };
  };

  config = mkIf cfg.enable {
    home.packages = [cfg.package];

    # Main config file.
    xdg.configFile."ticket/config.toml" = mkIf (cfg.settings != {}) {
      source = tomlFormat.generate "ticket-config" cfg.settings;
    };
  };
}

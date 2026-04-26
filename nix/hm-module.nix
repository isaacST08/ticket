{
  config,
  lib,
  pkgs,
  ...
}: let
  inherit (lib) map optionalString concatStringsSep;
  inherit (lib.modules) mkIf;
  inherit (lib.options) mkEnableOption mkOption mkPackageOption;

  cfg = config.programs.ticket;

  tomlFormat = pkgs.formats.toml {};

  aliasPkg = aliasList: {
    lib,
    stdenv,
    installShellFiles,
  }: let
    _aliasList = map (e:
      if lib.typeOf e == "string"
      then {
        alias = e;
        ticketType = e;
      }
      else e)
    aliasList;

    genAliasBinBlock = a: t:
    # sh
    ''
      cat > $out/bin/${a} <<EOF
      #!/bin/sh
      ${lib.getExe cfg.package} ${t} "\$@"
      EOF
      chmod +x $out/bin/${a}
    '';

    genCompletionsBlock = a:
    # sh
    ''
      installShellCompletion --cmd ${a} \
        --bash <(ticket --completions bash --completions-cmd ${a} | sed 's/\[TICKET_TYPE] //g') \
        --fish <(ticket --completions fish --completions-cmd ${a} | sed 's/\[TICKET_TYPE] //g') \
        --zsh <(ticket --completions zsh --completions-cmd ${a} | sed 's/\[TICKET_TYPE] //g')
    '';
  in
    stdenv.mkDerivation {
      pname = "ticket-aliases";
      version = cfg.package.version;

      dontUnpack = true;
      phases = ["installPhase" "postInstall"];

      nativeBuildInputs = [installShellFiles cfg.package];

      installPhase = ''
        mkdir -p $out/bin

        ${concatStringsSep "\n\n" (map (e: genAliasBinBlock e.alias e.ticketType) _aliasList)}
      '';

      postInstall =
        optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform)
        (concatStringsSep "\n\n" (map (e: genCompletionsBlock e.alias) _aliasList));

      meta = {
        inherit (cfg.package.meta) platforms;
        description = "Ticket aliases";
      };
    };
in {
  meta.maintainers = with lib.maintainers; [isaacST08];

  options.programs.ticket = {
    enable = mkEnableOption "ticket";
    package = mkPackageOption pkgs "ticket" {};

    quickCommands = mkOption {
      type = with lib.types; listOf (either str attrs);
      description = ''
        A list of quick hand alias for quickly making tickets.

        The name of the quick command is filled in as the first argument of
        `ticket`.
      '';
      default = [];
      example = [
        "todo"
        {
          alias = "nix-todo";
          ticketType = "NixOS";
        }
      ];
    };

    settings = mkOption {
      inherit (tomlFormat) type;
      description = "Configuration options.";
      default = {};
      example = {
        ip_addr = "192.168.0.123";
        port = 9100;
        width = 576;
      };
    };
  };

  config = mkIf cfg.enable {
    home.packages = [
      cfg.package
      (pkgs.callPackage (aliasPkg cfg.quickCommands) {})
    ];

    # Main config file.
    xdg.configFile."ticket/config.toml" = mkIf (cfg.settings != {}) {
      source = tomlFormat.generate "ticket-config" cfg.settings;
    };
  };
}

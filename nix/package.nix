{
  lib,
  rustPlatform,
  stdenv,
  installShellFiles,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "ticket";
  version = "0.2.0";

  src = ../.;

  cargoHash = "sha256-fzH1G1ffWSAE4sz3wSnF607HzRiuCax/VWQuGPV5RUQ=";

  nativeBuildInputs = [installShellFiles];

  postInstall =
    lib.optionalString (stdenv.buildPlatform.canExecute stdenv.hostPlatform)
    # bash
    ''
      installShellCompletion --cmd ticket \
        --bash <($out/bin/ticket --completions bash) \
        --fish <($out/bin/ticket --completions fish) \
        --zsh <($out/bin/ticket --completions zsh)
    '';

  meta = {
    description = "Ticket - A CLI tool for generating and printing styled tickets to a escpos printer";
    homepage = "https://codeberg.org/isaacST08/ticket/";
    license = lib.licenses.mit;
    mainProgram = "ticket";
    platforms = with lib.platforms; lib.flatten [linux darwin];
  };
})

{
  lib,
  rustPlatform,
}:
rustPlatform.buildRustPackage (finalAttrs: {
  pname = "ticket";
  version = "0.1.0";

  src = ../.;

  cargoHash = "sha256-6Wu92PZgJ1poSCUSFtVGRDxT07oTlH8Aci3pPpG5Yis=";

  meta = {
    description = "Ticket - A CLI tool for generating and printing styled tickets to a escpos printer";
    homepage = "https://codeberg.org/isaacST08/ticket/";
    license = lib.licenses.mit;
    mainProgram = "ticket";
    platforms = with lib.platforms; lib.flatten [linux darwin];
  };
})

{ lib
, rustPlatform
}:

rustPlatform.buildRustPackage {
  pname = "ournix-wizard";
  version = "0.1.0";

  src = ../wizard;

  cargoLock = {
    lockFile = ../wizard/Cargo.lock;
  };

  meta = with lib; {
    description = "Ournix hardware scanner, disk role resolver, flake generator, and ratatui installer wizard";
    license = licenses.agpl3Plus;
    mainProgram = "ournix";
    platforms = platforms.linux;
  };
}

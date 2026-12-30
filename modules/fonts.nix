{
  pkgs,
  config,
  lib,
  ...
}:
let
  input-fonts-nf = pkgs.input-fonts.overrideAttrs (_: {
    patchPhase = ''
      mkdir tmp
      for path in InputMono InputSans; do
        find Input_Fonts/$path -iname "*.ttf" -exec ${pkgs.nerd-font-patcher}/bin/nerd-font-patcher {} -out Input_Fonts/$path \;
      done
    '';
  });
in
{
  fonts = {
    enableDefaultPackages = true;
    packages =
      with pkgs;
      [
        helvetica-neue-lt-std
        nerd-fonts.blex-mono
      ]
      ++ lib.optional (config.networking.hostName != "razorback") input-fonts-nf;

    fontDir.enable = true;
    fontconfig = {
      defaultFonts = {
        serif = [
          "Input Serif"
          "Ubuntu"
        ];
        sansSerif = [
          "Input Sans"
          "Ubuntu"
        ];
        monospace = [
          "Input Mono"
          "Ubuntu"
        ];
      };
    };
  };
}

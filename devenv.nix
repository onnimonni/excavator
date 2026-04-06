{ pkgs, lib, config, inputs, ... }:

{
  packages = [ pkgs.git ];

  languages.elixir = {
    enable = true;
    package = pkgs.elixir_1_18;
  };

  enterShell = ''
    elixir --version
  '';
}

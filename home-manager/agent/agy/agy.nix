{ pkgs, lib, config, ... }:

{
  programs.antigravity-cli = {
    enable = true;
    context.GEMINI = ../agent-context.md;
  };
}

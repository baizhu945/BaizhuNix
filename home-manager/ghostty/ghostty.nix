{ pkgs, ... }: 

{
  programs.ghostty = {
    enable = true;

    # Enable for whichever shell you plan to use!
    enableZshIntegration = true;

    installBatSyntax = true;
    installVimSyntax = true;

    settings = {
      cursor-style-blink = false;
      cursor-color = "#bae1e6";
      mouse-hide-while-typing = true;
      font-family = "Anthropic Mono CJK NF Full Lig Soft";
      font-size = "11";
      adjust-cell-height = "10%";
      theme = "Bright Lights";

      custom-shader = "~/.config/ghostty/shaders/cursor_tail.glsl";
      custom-shader-animation = "always";
    };
  };

  home.file = {
    # Thanks for https://github.com/sahaj-b/ghostty-cursor-shaders
    ".config/ghostty/shaders/cursor_tail.glsl".source = ./ghostty-cursor_tail.glsl;
  };
}

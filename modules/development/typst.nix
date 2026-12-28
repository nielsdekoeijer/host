{ ... }: {
  flake.modules.nixos.devTypst.home-manager.sharedModules = [
    ({ pkgs, ... }: {
      home.packages = [ pkgs.typst ];
      programs.neovim = {
        extraPackages = [
          pkgs.tinymist
          pkgs.typstyle
        ];
        plugins = with pkgs.vimPlugins.nvim-treesitter; [
          parsers.typst
          queries.typst
          pkgs.vimPlugins.typst-preview-nvim
        ];
        initLua = ''
          vim.lsp.config('tinymist', {
            settings = { formatterMode = 'typstyle' },
          })
          vim.lsp.enable('tinymist')
        '';
      };
    })
  ];
}

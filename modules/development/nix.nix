{ ... }: {
  flake.modules.nixos.devNix.home-manager.sharedModules = [
    ({ pkgs, ... }: {
      home.packages = [ pkgs.nixfmt ];
      programs.neovim = {
        extraPackages = [ pkgs.nixd ];
        plugins = with pkgs.vimPlugins.nvim-treesitter; [
          parsers.nix
          queries.nix
        ];
        initLua = ''
          vim.lsp.config('nixd', {
            settings = { nixd = { formatting = { command = { 'nixfmt' } } } },
          })
          vim.lsp.enable('nixd')
        '';
      };
    })
  ];
}

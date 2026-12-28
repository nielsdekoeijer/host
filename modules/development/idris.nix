{ ... }: {
  flake.modules.nixos.devIdris.home-manager.sharedModules = [
    ({ pkgs, ... }: {
      home.packages = [ pkgs.idris2 ];
      programs.neovim = {
        extraPackages = [ pkgs.idris2Packages.idris2Lsp ];
        plugins = with pkgs.vimPlugins.nvim-treesitter; [
          parsers.idris
          queries.idris
        ];
        initLua = ''
          vim.filetype.add({ extension = { idr = 'idris2', lidr = 'idris2' } })
          vim.treesitter.language.register('idris', 'idris2')
          vim.lsp.enable('idris2_lsp')
        '';
      };
    })
  ];
}

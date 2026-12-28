{ ... }: {
  flake.modules.nixos.devPython.home-manager.sharedModules = [
    ({ pkgs, ... }: {
      programs.neovim = {
        extraPackages = [
          pkgs.ty
          pkgs.ruff
        ];
        plugins = with pkgs.vimPlugins.nvim-treesitter; [
          parsers.python
          queries.python
        ];
        initLua = ''
          vim.lsp.enable({ 'ty', 'ruff' })
        '';
      };
    })
  ];
}

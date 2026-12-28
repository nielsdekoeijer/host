{ ... }: {
  flake.modules.nixos.devCpp.home-manager.sharedModules = [
    ({ pkgs, ... }: {
      # Use the login PATH so work's high-priority clangd wrapper takes precedence.
      home.packages = [ pkgs.llvmPackages_21.clang-tools ];
      programs.neovim = {
        plugins = with pkgs.vimPlugins.nvim-treesitter; [
          parsers.c
          queries.c
          parsers.cpp
          queries.cpp
          parsers.cmake
          queries.cmake
          parsers.make
          queries.make
        ];
        initLua = ''
          vim.lsp.config('clangd', {
            cmd = {
              'clangd',
              '--clang-tidy',
              '--background-index',
              '--background-index-priority=normal',
              '--offset-encoding=utf-8',
              '--completion-style=detailed',
              '--header-insertion=never',
              '--all-scopes-completion',
              '--pch-storage=memory',
              '--limit-references=2000',
              '--limit-results=200',
              '-j=8',
            },
            root_markers = { '.clangd', 'compile_commands.json' },
            filetypes = { 'c', 'cpp' },
          })
          vim.api.nvim_create_autocmd('LspAttach', {
            callback = function(ev)
              local client = vim.lsp.get_client_by_id(ev.data.client_id)
              if client and client.name == 'clangd' then
                vim.keymap.set('n', '<leader>o', '<cmd>LspClangdSwitchSourceHeader<CR>',
                  { buffer = ev.buf, desc = 'Switch source/header' })
              end
            end,
          })
          vim.lsp.enable('clangd')
        '';
      };
    })
  ];
}

local tools = require("config.language-tools")

return {
    {
        "neovim/nvim-lspconfig",
        opts = {
            format = {
                formatting_options = { tabSize = 4, insertSpaces = true },
            },
            -- Configure these servers without automatically starting them.
            setup = {
                ["*"] = function(server, opts)
                    local on_demand = {
                        bashls = true,
                        pyright = true,
                        rust_analyzer = true,
                        asm_lsp = false,
                    }
                    if on_demand[server] then
                        vim.lsp.config(server, opts)
                        return true -- Enable with :lua vim.lsp.enable("<server>").
                    end
                end,
            },
            servers = {
                clangd = { enabled = true },
                bashls = { enabled = true },
                pyright = { enabled = true },
                rust_analyzer = {
                    enabled = true,
                    mason = false,
                    root_dir = tools.root_dir("rust", { "Cargo.toml", ".git" }),
                },
                asm_lsp = {
                    enabled = true,
                    mason = false,
                    filetypes = { "nasm" },
                    root_dir = tools.root_dir("asm", { ".asm-lsp.toml", ".git" }),
                },
                nil_ls = {
                    enabled = true,
                    mason = false,
                    root_dir = tools.root_dir("nix", { "flake.nix", ".git" }),
                    settings = {
                        ["nil"] = {
                            formatting = { command = { "nixfmt" } },
                        },
                    },
                },
                lua_ls = {
                    enabled = true,
                    settings = {
                        Lua = {
                            format = {
                                defaultConfig = {
                                    indent_style = "space",
                                    indent_size = "4",
                                },
                            },
                        },
                    },
                },
            },
        },
    },
}

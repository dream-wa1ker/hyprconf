local tools = require("config.language-tools")

return {
  {
    "stevearc/conform.nvim",
    opts = {
      default_format_opts = {
        formatting_options = { tabSize = 4, insertSpaces = true },
      },
      formatters_by_ft = {
        c = { "clang_format" },
        cpp = { "clang_format" },
        sh = { "shfmt" },
        bash = { "shfmt" },
        rust = { "rustfmt" },
        nix = { "nixfmt" },
        nasm = { "reasm" },
        python = { "black" },
        lua = {},
      },
      formatters = {
        shfmt = {
          append_args = { "-i", "4" },
        },
        rustfmt = {
          condition = function(_, ctx) return tools.active("rust", ctx.filename) end,
          append_args = { "--config", "hard_tabs=false,tab_spaces=4" },
        },
        nixfmt = {
          condition = function(_, ctx) return tools.active("nix", ctx.filename) end,
        },
        reasm = {
          condition = function(_, ctx) return tools.active("asm", ctx.filename) end,
          command = "reasm",
          args = { "--stdin-filepath", "$FILENAME", "--dialect", "nasm", "--set", "indent.instruction=4", "--set", "indent.tab_width=4" },
          stdin = true,
        },
        clang_format = {
          prepend_args = {
            "--style={BasedOnStyle: InheritParentConfig, IndentWidth: 4, ContinuationIndentWidth: 4, TabWidth: 4, UseTab: Never, ColumnLimit: 0}",
          },
        },
      },
    },
  },
  {
    "mason-org/mason.nvim",
    opts = {
      ensure_installed = { "clang-format", "shfmt", "black" },
    },
  },
}

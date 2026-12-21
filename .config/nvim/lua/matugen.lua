 local M = {}

function M.setup()
  require('base16-colorscheme').setup({
    base00 = '#121316',
    base01 = '#1e2022',
    base02 = '#292a2c',
    base03 = '#8d9198',
    base04 = '#c3c7ce',
    base05 = '#e3e2e5',
    base06 = '#e3e2e5',
    base07 = '#e3e2e5',
    base08 = '#ffb4ab',
    base09 = '#e3b9e5',
    base0A = '#bcc7d8',
    base0B = '#aac9ef',
    base0C = '#e3b9e5',
    base0D = '#aac9ef',
    base0E = '#bcc7d8',
    base0F = '#d8e3f5',
  })

  local hi = function(group, opts)
    vim.api.nvim_set_hl(0, group, opts)
  end

  -- telescope.nvim
  hi('TelescopeNormal',         { fg = '#e3e2e5',          bg = '#121316' })
  hi('TelescopeBorder',         { fg = '#8d9198',             bg = '#121316' })
  hi('TelescopePromptNormal',   { fg = '#e3e2e5',          bg = '#121316' })
  hi('TelescopePromptBorder',   { fg = '#8d9198',             bg = '#121316' })
  hi('TelescopePromptPrefix',   { fg = '#aac9ef',             bg = '#121316' })
  hi('TelescopePromptCounter',  { fg = '#c3c7ce',  bg = '#121316' })
  hi('TelescopePromptTitle',    { fg = '#121316',             bg = '#aac9ef' })
  hi('TelescopePreviewTitle',   { fg = '#121316',             bg = '#bcc7d8' })
  hi('TelescopeResultsTitle',   { fg = '#121316',             bg = '#e3b9e5' })
  hi('TelescopeSelection',      { fg = '#e3e2e5',          bg = '#292a2c' })
  hi('TelescopeSelectionCaret', { fg = '#aac9ef',             bg = '#292a2c' })
  hi('TelescopeMatching',       { fg = '#aac9ef',             bold = true })

  -- mini.pick
  hi('MiniPickNormal',         { fg = '#e3e2e5',          bg = '#121316' })
  hi('MiniPickBorder',         { fg = '#8d9198',             bg = '#121316' })
  hi('MiniPickPrompt',   { fg = '#e3e2e5',          bg = '#121316' })
  hi('MiniPickPromptPrefix',   { fg = '#aac9ef',             bg = '#121316' })
  hi('MiniPickBorderText',    { fg = '#121316',             bg = '#aac9ef' })
  hi('MiniPickMatchCurrent',      { fg = '#e3e2e5',          bg = '#292a2c' })
  hi('MiniPickPromptCaret', { fg = '#aac9ef',             bg = '#292a2c' })
  hi('MiniPickMatchRanges',       { fg = '#aac9ef',             bold = true })
end

-- Register a signal handler for SIGUSR1 (matugen updates).
-- The handler re-requires this module, which re-runs the code below, so the
-- previous handle is stopped first; otherwise handlers double on every signal.
if _G.__matugen_signal then
  _G.__matugen_signal:stop()
  _G.__matugen_signal:close()
end

local signal = vim.uv.new_signal()
_G.__matugen_signal = signal
signal:start(
  'sigusr1',
  vim.schedule_wrap(function()
    package.loaded['matugen'] = nil
    require('matugen').setup()
  end)
)

return M

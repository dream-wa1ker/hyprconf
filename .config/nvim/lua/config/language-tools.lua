local M = {}

-- Tools are inherited from nix develop; never add an editor-wide tools PATH.
function M.active(language, filename)
  if vim.env.NVIM_DEV_LANGUAGE ~= language then
    return false
  end
  local root = vim.fn.expand("~/Workspace/" .. language)
  root = vim.uv.fs_realpath(root) or root
  filename = vim.fs.normalize(filename or vim.api.nvim_buf_get_name(0))
  local parent = vim.uv.fs_realpath(vim.fs.dirname(filename))
  filename = vim.uv.fs_realpath(filename) or (parent and vim.fs.joinpath(parent, vim.fs.basename(filename))) or filename
  return filename:sub(1, #root + 1) == root .. "/"
end

function M.root_dir(language, markers)
  return function(bufnr, on_dir)
    local filename = vim.api.nvim_buf_get_name(bufnr)
    if M.active(language, filename) then
      on_dir(vim.fs.root(filename, markers) or vim.fs.dirname(filename))
    end
  end
end

vim.filetype.add({
  extension = { asm = "nasm", nasm = "nasm" },
})

return M

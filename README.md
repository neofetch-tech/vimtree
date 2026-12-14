# VimTree

A small project explorer for classic Vim, written in Vimscript. It requires no external programs or Vim plugins.

## Install

Copy `plugin/vimtree.vim` into your Vim plugin directory:

- **Linux/macOS:** `~/.vim/plugin/vimtree.vim`
- **Windows:** `%USERPROFILE%\vimfiles\plugin\vimtree.vim`

Restart Vim, or source the plugin file manually.

## Use

The tree opens automatically when Vim starts and takes the current project as its root. If Vim is started with a file or directory, VimTree uses that location and searches parent folders for common project markers such as `.git`, `package.json`, `pyproject.toml`, `Cargo.toml`, and `go.mod`.

In the tree:

- **j / k** — move down / up
- **h** — collapse the current folder, or move to its parent
- **l** — expand a folder / enter its first child, or open a file
- **Enter** — toggle a folder or open a file
- **r** — refresh
- **q** — close the tree
- **Ctrl+B** — toggle the tree

Use `:VimTree path/to/project` to switch the open tree to another directory. Set `let g:vimtree_open_on_start = 0` in your vimrc to disable automatic opening, `let g:vimtree_width = 36` to change the sidebar width (default 32), or `let g:vimtree_ascii = 0` to use Unicode arrows and tree lines instead of the ASCII-compatible default.

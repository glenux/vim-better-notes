# Tests

Run the tests from the repository root. They use the plugin's existing
dependency, [vim-misc](https://github.com/xolox/vim-misc). Set `VIM_MISC_PATH`
to its local checkout:

```sh
export VIM_MISC_PATH=/path/to/vim-misc
vim -Nu NONE -i NONE -n -es -V1 -S test/title-highlight.vim
vim -Nu NONE -i NONE -n -es -V1 -S test/slug.vim
vim -Nu NONE -i NONE -n -es -V1 -S test/slug-storage.vim
nvim --headless -u NONE -i NONE -n -V1 -S test/title-highlight.vim
nvim --headless -u NONE -i NONE -n -V1 -S test/slug.vim
nvim --headless -u NONE -i NONE -n -V1 -S test/slug-storage.vim
sh test/slug-integration.sh vim -Nu NONE -i NONE -n -es -V1
sh test/slug-integration.sh nvim --headless -u NONE -i NONE -n -V1
```

Run either command with the editor you have installed, or both to check both
editors. If `vim` points to Neovim on your system, use the actual Vim executable
(for example, `vim.basic` on Debian) for the first command.

`title-highlight.vim` checks that both `Projet` and `Projet étude SQL` are
highlighted through their last character, with and without enough titles to
trigger prefix factoring. It tests all three `regexpengine` settings and
checks that vim-notes leaves the global setting unchanged. It does not write
any note files.

`slug.vim` tests filename encoding in isolation: whitespace, literal dashes,
case, accents and path escaping. It does not open or write notes.
`slug-storage.vim` uses temporary notes to check title lookup, path selection
and guarded writes. Its dangling-link check requires `ln` on Unix.
`slug-integration.sh` runs the real plugin in isolated editor sessions, with
separate temporary notes and index paths. It covers the legacy defaults,
templates, option combinations, collisions and reopening notes after restart.
It verifies that `:Note` reopens notes after restart even when their filenames
start with a dot or match `wildignore`. Opening, following links with `gf`,
and deletion by title are tested against externally retitled notes. When a
word in a note link also names a real file, slug-mode `gf` prefers the link
only when it covers the full filename occurrence under the cursor. Legacy
navigation and plain filename lookup are also checked, as are forced writes
and deletion when a loaded note is replaced on disk.
The HTML metadata check uses `cat` as a stand-in for an external Markdown
renderer when available.

A failed assertion exits with a nonzero status.

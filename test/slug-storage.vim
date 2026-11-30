" Exercise slug storage independently of the plugin's commands.
set nomodeline encoding=utf-8 hidden
if !filereadable($VIM_MISC_PATH . '/autoload/xolox/misc.vim')
  echoerr 'Set VIM_MISC_PATH to the vim-misc checkout'
  cquit
endif
execute 'set runtimepath^=' . fnameescape($VIM_MISC_PATH)
execute 'set runtimepath^=' . fnameescape(getcwd())

let s:root = tempname()
let s:dir = s:root . '/Notes Avec Espaces'
call mkdir(s:dir, 'p')
let g:notes_suffix = '.TXT'

function! s:write() abort
  let title = xolox#misc#str#trim(getline(1))
  let proposed = get(b:, 'slug_proposed',
        \ xolox#notes#slug#path(s:dir, title, g:notes_suffix, 1, get(b:, 'slug_slash', 0)))
  let result = xolox#notes#slug#write(title, proposed, get(b:, 'slug_saved', {}), v:cmdbang ? '!' : '')
  call assert_false(result.source_kept, 'source removed after a successful rename')
  let b:slug_saved = xolox#notes#slug#saved_state(result.path, title)
endfunction

function! s:edit(path, saved) abort
  execute 'edit!' fnameescape(a:path)
  let b:slug_saved = a:saved ? xolox#notes#slug#saved_state(expand('%:p'), xolox#misc#str#trim(getline(1))) : {}
endfunction

function! s:expect_error(command, pattern) abort
  try
    execute a:command
    call assert_report('Expected failure: ' . a:command . ' (' . a:pattern . ')')
  catch
    call assert_match(a:pattern, v:exception, a:command)
  endtry
endfunction

augroup TestSlugStorage
  autocmd!
  autocmd BufWriteCmd * call s:write()
augroup END

try
  let s:legacy = s:dir . '/Projet Historique.TXT'
  let s:slug = s:dir . '/projet-étude.TXT'
  let s:blank = s:dir . '/fichier--sans-titre.TXT'
  let s:slash = s:dir . '/projet--alpha.TXT'
  let s:literal = s:dir . '/literal--title.TXT'
  call writefile(['  Projet Historique  ', 'legacy body'], s:legacy)
  call writefile(['Projet Étude', 'slug body'], s:slug)
  call writefile(['', 'This second line is not the title'], s:blank)
  call writefile(['Projet / Alpha', 'slash body'], s:slash)
  call writefile(['Literal--Title'], s:literal)
  call assert_equal('Projet Historique', xolox#notes#slug#title(s:legacy, 0))
  call assert_equal('  Projet Historique  ', readfile(s:legacy)[0], 'title discovery is read-only')
  call assert_equal('Projet Étude', xolox#notes#slug#title(s:slug, 0))
  call assert_equal('fichier--sans-titre', xolox#notes#slug#title(s:blank, 0))
  call assert_equal('fichier / sans-titre', xolox#notes#slug#title(s:blank, 1))
  call assert_equal('a---b', xolox#notes#slug#title(s:dir . '/a---b.TXT', 1))
  call assert_equal('Literal--Title', xolox#notes#slug#title(s:literal, 1))
  call assert_equal(s:slug, xolox#notes#slug#path(s:dir, 'Projet Étude', g:notes_suffix, 1, 0))
  call assert_equal(s:dir . '/projet-%2f-alpha.TXT', xolox#notes#slug#path(s:dir, 'Projet / Alpha', g:notes_suffix, 1, 0))
  call assert_equal(s:slash, xolox#notes#slug#path(s:dir, 'Projet / Alpha', g:notes_suffix, 1, 1))
  call assert_equal('', xolox#notes#slug#path(s:dir, '..', '', 1, 0))

  " Historical path survives a save with no title change.
  call s:edit(s:legacy, 1)
  call setline(2, 'new legacy body')
  write
  call assert_equal(s:legacy, expand('%:p'))
  call assert_equal('new legacy body', readfile(s:legacy)[1])
  call assert_false(filereadable(s:dir . '/projet-historique.TXT'))

  " Creation and forced rename must not target an existing note's slug.
  call s:expect_error('call xolox#notes#slug#check_new_path("Projet-Étude", s:slug)', 'path already occupied')
  call setline(1, 'Projet-Étude')
  call s:expect_error('write!', 'path already occupied')
  call assert_equal(s:legacy, expand('%:p'), 'keep source buffer on collision')
  call assert_equal(['Projet Étude', 'slug body'], readfile(s:slug))
  call assert_equal('  Projet Historique  ', readfile(s:legacy)[0])
  let b:slug_slash = 1
  call setline(1, 'Projet--Alpha')
  call s:expect_error('write!', 'path already occupied')
  unlet b:slug_slash
  call assert_equal(['Projet / Alpha', 'slash body'], readfile(s:slash))

  " A failed write must not remove the source or leave its buffer at the destination.
  let b:slug_proposed = s:dir . '/Nonexistent/target.TXT'
  call s:expect_error('write!', 'E212:')
  unlet b:slug_proposed
  call assert_equal(s:legacy, expand('%:p'), 'keep source buffer after an I/O failure')
  call assert_true(filereadable(s:legacy))

  " A successful rename may remove the original file, but not a different note.
  call setline(1, 'Nouveau titre')
  write!
  let s:renamed = s:dir . '/nouveau-titre.TXT'
  call assert_equal(s:renamed, expand('%:p'))
  call assert_equal(['Nouveau titre', 'new legacy body'], readfile(s:renamed))
  call assert_false(filereadable(s:legacy))
  call assert_equal(['Projet Étude', 'slug body'], readfile(s:slug))
  call setline(2, 'second save')
  write
  call assert_equal(['Nouveau titre', 'second save'], readfile(s:renamed), 'unforced save after rename')

  " Replacing a source with a blank-titled file must not enable an overwrite.
  let s:blank_replacement = s:dir . '/blank-replacement.TXT'
  call writefile(['Blank replacement', 'original'], s:blank_replacement)
  call s:edit(s:blank_replacement, 1)
  call setline(2, 'local edit')
  call writefile(['', 'external contents'], s:blank_replacement)
  call s:expect_error('write!', 'Source changed or cannot be verified')
  call assert_equal(['', 'external contents'], readfile(s:blank_replacement))
  call assert_equal(s:blank_replacement, expand('%:p'))
  call assert_true(&modified, 'keep pending edit after refusal')

  " A hook can replace the source with a different note of the same title
  " and size. Do not copy the buffer elsewhere and unlink the replacement.
  let s:same_title = s:dir . '/same-title.TXT'
  let s:replacement = ['Same title', 'after!']
  let s:rename_target = s:dir . '/another-title.TXT'
  call writefile(['Same title', 'before'], s:same_title)
  call s:edit(s:same_title, 1)
  call setline(1, 'Another title')
  autocmd TestSlugStorage BufWritePre * call writefile(s:replacement, s:same_title)
  call s:expect_error('write!', 'Source changed or cannot be verified')
  autocmd! TestSlugStorage BufWritePre
  call assert_equal(s:replacement, filereadable(s:same_title) ? readfile(s:same_title) : [])
  call assert_false(filereadable(s:rename_target))
  call assert_equal(s:same_title, expand('%:p'))

  let s:missing = s:dir . '/disappeared.TXT'
  call writefile(['Disappeared'], s:missing)
  call s:edit(s:missing, 1)
  call setline(2, 'local edit')
  call assert_equal(0, delete(s:missing))
  call s:expect_error('write!', 'Source changed or cannot be verified')
  call assert_false(filereadable(s:missing), 'do not recreate a removed source implicitly')

  " A draft whose name becomes occupied does not own the new file.
  let s:draft = s:dir . '/brouillon.TXT'
  call s:edit(s:draft, 0)
  call setline(1, 'Brouillon')
  call writefile(['External note'], s:draft)
  call s:expect_error('write!', 'path already occupied')
  call assert_equal(['External note'], readfile(s:draft))
  call setline(1, 'Brouillon autre')
  write!
  call assert_equal(['Brouillon autre'], readfile(s:dir . '/brouillon-autre.TXT'))
  call assert_equal(['External note'], readfile(s:draft), 'draft did not own its previous path')

  " Recheck after BufWritePre, including when a hook creates the destination.
  let s:race = s:dir . '/collision-tardive.TXT'
  let s:original = expand('%:p')
  call setline(1, 'Collision tardive')
  autocmd TestSlugStorage BufWritePre * call writefile(['Hook data'], s:race)
  call s:expect_error('write!', 'path already occupied')
  autocmd! TestSlugStorage BufWritePre
  call assert_equal(['Hook data'], readfile(s:race))
  call assert_equal(['Brouillon autre'], readfile(s:original))

  call setline(1, 'Titre avant événement')
  autocmd TestSlugStorage BufWritePre * call setline(1, 'Titre après événement')
  call s:expect_error('write!', 'Note title changed during BufWritePre')
  autocmd! TestSlugStorage BufWritePre
  call assert_false(filereadable(s:dir . '/titre-avant-événement.TXT'))
  call assert_equal(['Brouillon autre'], readfile(s:original))

  " An open, unwritten destination also counts as occupied.
  let s:open = s:dir . '/note-ouverte.TXT'
  call s:edit(s:open, 0)
  call setline(1, 'Unwritten note')
  let s:other_buffer = bufnr('%')
  call s:expect_error('call xolox#notes#slug#check_new_path("Note ouverte", s:open)', 'path already occupied')
  call s:edit(s:original, 1)
  call setline(1, 'Note ouverte')
  call s:expect_error('write!', 'path already occupied')
  call assert_equal(['Unwritten note'], getbufline(s:other_buffer, 1, '$'))
  call assert_false(filereadable(s:open))

  if has('unix') && executable('ln')
    let s:dangling = s:dir . '/lien.TXT'
    call system('ln -s ' . shellescape(s:dir . '/Inexistant') . ' ' . shellescape(s:dangling))
    call assert_equal(0, v:shell_error, 'create dangling link fixture')
    call assert_equal(s:dangling, xolox#notes#slug#path(s:dir, 'Lien', g:notes_suffix, 1, 0))
    call s:expect_error('call xolox#notes#slug#check_new_path("Lien", s:dangling)', 'path already occupied')
  endif
catch
  call add(v:errors, v:exception . ' at ' . v:throwpoint)
finally
  call delete(s:root, 'rf')
endtry

if !empty(v:errors)
  for s:error in v:errors
    echomsg s:error
  endfor
  cquit
endif
qa!

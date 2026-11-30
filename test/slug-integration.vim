" Run through test/slug-integration.sh, with a fresh process for every scenario.
set nomodeline encoding=utf-8 hidden
if !filereadable($VIM_MISC_PATH . '/autoload/xolox/misc.vim')
      \ || empty($NOTES_TEST_ROOT) || !isdirectory($NOTES_TEST_ROOT)
      \ || $NOTES_TEST_CASE !~# '^[a-z-]\+$'
  echoerr 'Run through test/slug-integration.sh with VIM_MISC_PATH set'
  cquit
endif
execute 'set runtimepath^=' . fnameescape($VIM_MISC_PATH)
execute 'set runtimepath^=' . fnameescape(getcwd())
let s:scenario = $NOTES_TEST_CASE
let s:shared = index(['both', 'restart', 'disabled-after'], s:scenario) >= 0
let s:root = $NOTES_TEST_ROOT . '/' . (s:shared ? 'shared' : s:scenario)
let s:dir = s:root . '/Notes Avec Espaces'
let s:title = 'Projet Étude / Alpha'
let s:both_filename = s:dir . '/projet-étude--alpha.TXT'
let s:dotfile = s:dir . '/.projet-secret.TXT'
let s:ignored_slug = s:dir . '/ignored-note.TXT'
let s:ignore_patterns = 'ignored-note.TXT,.projet-secret.TXT'
let s:historical = s:dir . '/Note Historique.TXT'
call mkdir(s:dir, 'p')
let g:notes_directories = [s:dir]
let g:notes_suffix = '.TXT'
let g:notes_tagsindex = s:root . '/tags.txt'
let g:notes_recentindex = s:root . '/recent.txt'
let g:notes_indexfile = s:root . '/search.pickle'
let $VIM_NOTES_TEMPLATE = ''
if s:shared
  let &wildignore = s:ignore_patterns
endif

if index(['base', 'lower', 'slash', 'both', 'restart', 'retitled-on-disk',
      \ 'link-retitled-on-disk', 'link-path-collision', 'delete-retitled-on-disk',
      \ 'read-replacement', 'delete-replacement'], s:scenario) >= 0
  let g:notes_slugify = 1
endif
if index(['inert', 'lower', 'both', 'restart', 'disabled-after'], s:scenario) >= 0
  let g:notes_slugify_lowercase = 1
endif
if index(['inert', 'slash', 'both', 'restart', 'disabled-after'], s:scenario) >= 0
  let g:notes_slugify_slash = 1
endif
let g:notes_title_sync = s:scenario ==# 'restart' ? 'rename_file' : 'no'

if index(['environment', 'explicit', 'disabled-template'], s:scenario) >= 0
  let $VIM_NOTES_TEMPLATE = s:root . '/environment model'
  call writefile(['ENV title', 'ENV body'], $VIM_NOTES_TEMPLATE)
endif
if s:scenario ==# 'explicit'
  let g:notes_new_note_template = s:root . '/explicit model'
  call writefile(['Explicit title', 'Explicit body'], g:notes_new_note_template)
elseif s:scenario ==# 'disabled-template'
  let g:notes_new_note_template = ''
elseif s:scenario ==# 'missing'
  let g:notes_new_note_template = s:root . '/missing model'
elseif s:scenario ==# 'both'
  call writefile(['Note Historique', 'Historical text'], s:historical)
  call writefile(["topic\tstale-legacy-entry"], g:notes_tagsindex)
elseif s:scenario ==# 'restart'
  call writefile(['', 'This second line is not the title'], s:dir . '/fichier--sans-titre.TXT')
  call writefile(['Literal--Title'], s:dir . '/literal--title.TXT')
  call writefile(['Duplicate'], s:dir . '/dup-one.TXT')
  call writefile(['Duplicate'], s:dir . '/dup-two.TXT')
  call mkdir(s:dir . '/visible', 'p')
  call mkdir(s:dir . '/.hidden', 'p')
  call writefile(['.Note imbriquée'], s:dir . '/visible/.note-imbriquée.TXT')
  call writefile(['Internal file'], s:dir . '/.hidden/internal.TXT')
elseif s:scenario ==# 'read-replacement'
  let s:read_path = s:dir . '/Read race.TXT'
  let s:read_replacement = s:root . '/Replacement'
  call writefile(['Read race', 'before'], s:read_path)
  call writefile(['Read race', 'remote'], s:read_replacement)
  if has('unix') && executable('touch')
    " Keep Vim's own mtime check from obscuring the plugin regression.
    call system('touch -t 200001010000 ' . shellescape(s:read_path) . ' ' . shellescape(s:read_replacement))
    call assert_equal(0, v:shell_error, 'match fixture timestamps')
  endif
  call assert_equal(getfsize(s:read_path), getfsize(s:read_replacement), 'same-size replacement')
  augroup TestSlugReadReplacement
    autocmd!
    " Installed before PluginNotes, after Vim populated the buffer.
    autocmd BufReadPost *.TXT call assert_equal(0, rename(s:read_replacement, s:read_path))
  augroup END
elseif s:scenario ==# 'delete-replacement'
  let s:unverified_path = s:dir . '/Unverified.TXT'
  call writefile(['Unverified', 'body'], s:unverified_path)
elseif index(['retitled-on-disk', 'link-retitled-on-disk'], s:scenario) >= 0
  let s:original_path = s:dir . '/historical-filename.TXT'
  call writefile(['Draft title', '@topic Original body'], s:original_path)
  if s:scenario ==# 'link-retitled-on-disk'
    call writefile(['Final', 'A different note'], s:dir . '/short-title.TXT')
  endif
  let s:keep_mtime = has('unix') && executable('touch')
  if s:keep_mtime
    let s:set_mtime = 'touch -t 200001010000 ' . shellescape(s:original_path)
    call system(s:set_mtime)
    call assert_equal(0, v:shell_error, 'set fixture timestamp')
  endif
elseif s:scenario ==# 'delete-retitled-on-disk'
  let s:delete_path = s:dir . '/historical-filename.TXT'
  let s:other_path = s:dir . '/Final-title.TXT'
  let s:ambiguous_path = s:dir . '/Ambiguous.TXT'
  call writefile(['Draft title', 'Original body'], s:delete_path)
  call writefile(['Another note', 'Keep this file'], s:other_path)
  call writefile(['Different title', 'Keep this file too'], s:ambiguous_path)
elseif s:scenario =~# 'link-path-collision$'
  let s:link_note = s:dir . '/stored-note.TXT'
  let s:competing_file = s:root . '/syntax'
  let s:ordinary_file = s:root . '/manual.txt'
  let s:repeated_link_note = s:dir . '/repeated-link.TXT'
  let s:reference = s:dir . '/Reference.TXT'
  call writefile(['Guide de syntax avancé', 'Note body'], s:link_note)
  call writefile(['Manual', 'A different note'], s:dir . '/manual-note.TXT')
  call writefile(['manual.txt et manual', 'Repeated-name note'], s:repeated_link_note)
  call writefile(['Ordinary syntax file'], s:competing_file)
  call writefile(['Ordinary manual file'], s:ordinary_file)
  call writefile(['Reference', 'See Guide de syntax avancé here.', 'Open manual.txt here.',
        \ 'Voir → manual.txt et manual.txt'], s:reference)
endif

function! s:expect_error(command, pattern) abort
  try
    execute a:command
    call assert_report('Expected failure: ' . a:command . ' (' . a:pattern . ')')
  catch
    call assert_match(a:pattern, v:exception, a:command)
  endtry
endfunction

function! s:check_help() abort
  let completions = xolox#notes#cmd_complete('', 'Note Note taking ', 17)
  for title in ['Note taking syntax', 'Note taking commands']
    call assert_true(has_key(xolox#notes#get_fnames_and_titles(1), g:notes_shadowdir . '/' . title))
    call assert_true(index(completions, split(title)[-1]) >= 0, 'help completion: ' . title)
    Note
    call assert_equal('New note', getline(1))
    call assert_false(&modified)
    let draft = bufnr('%')
    call assert_true(search('Note \zstaking ' . split(title)[-1], 'w') > 0)
    normal gf
    call assert_equal(g:notes_shadowdir . '/' . title, expand('%:p'), 'gf: ' . title)
    call assert_equal(title, getline(1))
    execute 'bwipeout!' draft
  endfor
endfunction

try
  filetype plugin on
  runtime plugin/notes.vim
  if s:scenario ==# 'environment'
    Note
    call assert_equal(['ENV title', 'ENV body'], getline(1, '$'))
  elseif s:scenario ==# 'explicit'
    Note
    call assert_equal(['Explicit title', 'Explicit body'], getline(1, '$'))
  elseif s:scenario ==# 'disabled-template'
    Note
    call assert_equal(['New note'], getline(1, '$'))
    call assert_false(&modified)
  elseif s:scenario ==# 'missing'
    call s:expect_error('Note', 'E484:.*missing model')
  elseif s:scenario =~# 'link-path-collision$'
    execute 'lcd' fnameescape(s:root)
    execute 'edit' fnameescape(s:reference)
    call assert_true(search('syntax', 'w') > 0)
    normal gf
    let expected = g:notes_slugify ? s:link_note : s:competing_file
    call assert_equal(expected, expand('%:p'), 'gf priority when the word also names a file')
    call assert_equal(readfile(expected), getline(1, '$'))
    execute "normal! \<C-o>"
    call assert_equal(s:reference, expand('%:p'), 'gf adds a jump back to the reference')
    execute 'edit' fnameescape(s:reference)
    call cursor(3, match(getline(3), 'manual\.txt') + 1)
    normal gf
    call assert_equal(s:ordinary_file, expand('%:p'), 'ordinary filenames still work, even with a title prefix')
    call assert_equal(['Ordinary manual file'], getline(1, '$'))
    execute 'edit' fnameescape(s:reference)
    call cursor(4, match(getline(4), 'manual\.txt') + 1)
    normal gf
    let expected = g:notes_slugify ? s:repeated_link_note : s:ordinary_file
    call assert_equal(expected, expand('%:p'), 'first occurrence is fully inside the note link')
    execute 'edit' fnameescape(s:reference)
    call cursor(4, match(getline(4), 'et \zsmanual\.txt') + 3)
    call assert_equal('manual.txt', expand('<cfile>'))
    normal gf
    call assert_equal(s:ordinary_file, expand('%:p'), 'second occurrence is not fully inside the note link')
    call assert_equal(['Ordinary manual file'], getline(1, '$'))
  elseif index(['retitled-on-disk', 'link-retitled-on-disk'], s:scenario) >= 0
    call assert_equal('Draft title', xolox#notes#get_fnames_and_titles(0)[s:original_path])
    call assert_equal(['Draft title'], get(xolox#notes#tags#load_index(), 'topic', []))
    let old_size = getfsize(s:original_path)
    let old_mtime = getftime(s:original_path)
    call writefile(['Final title', '@topic Original body'], s:original_path)
    call assert_equal(old_size, getfsize(s:original_path))
    if s:keep_mtime
      call system(s:set_mtime)
      call assert_equal(0, v:shell_error, 'preserve fixture timestamp')
      call assert_equal(old_mtime, getftime(s:original_path))
    endif
    let new_slug = s:dir . '/Final-title.TXT'
    call assert_false(filereadable(new_slug), 'new slug is free')
    if s:scenario ==# 'link-retitled-on-disk'
      call setline(1, ['Reference', 'See Final title here.'])
      call xolox#notes#set_filetype()
      call assert_true(search('Final', 'w') > 0, 'put the cursor on the new link')
      normal gf
    else
      Note Final title
    endif
    call assert_equal(s:original_path, expand('%:p'), 'open the retitled note at its original path')
    call assert_equal(['Final title', '@topic Original body'], getline(1, '$'), 'do not open a new template')
    let titles = xolox#notes#get_titles(0)
    call assert_true(index(titles, 'Final title') >= 0, 'update cached title')
    call assert_true(index(titles, 'Draft title') < 0, 'drop stale title')
    call assert_equal(['Final title'], get(xolox#notes#tags#load_index(), 'topic', []), 'refresh tag titles')
    if s:scenario ==# 'retitled-on-disk'
      call setline(2, 'Edited body')
      write
      call assert_equal(['Final title', 'Edited body'], readfile(s:original_path))
      call assert_false(filereadable(new_slug), 'saving must not create a duplicate')
    else
      call assert_equal(['Final', 'A different note'], readfile(s:dir . '/short-title.TXT'))
    endif
  elseif s:scenario ==# 'delete-retitled-on-disk'
    call assert_equal('Draft title', xolox#notes#get_fnames_and_titles(0)[s:delete_path])
    call assert_equal(-1, bufnr(s:delete_path), 'target has never been opened')
    call writefile(['Final title', 'Original body'], s:delete_path)
    DeleteNote Final title
    call assert_false(filereadable(s:delete_path), 'delete the retitled note at its original path')
    call assert_equal(['Another note', 'Keep this file'], readfile(s:other_path), 'do not delete the guessed slug')
    let titles = xolox#notes#get_titles(0)
    call assert_true(index(titles, 'Draft title') < 0 && index(titles, 'Final title') < 0, 'remove deleted note from catalog')
    call writefile(['Another note', 'Keep this file too'], s:ambiguous_path)
    call s:expect_error('DeleteNote! Another note', 'without a unique existing note')
    call assert_equal(['Another note', 'Keep this file'], readfile(s:other_path))
    call assert_equal(['Another note', 'Keep this file too'], readfile(s:ambiguous_path))
  elseif s:scenario ==# 'read-replacement'
    Note Read race
    autocmd! TestSlugReadReplacement
    call assert_equal(s:read_path, expand('%:p'))
    call assert_equal(['Read race', 'before'], getline(1, '$'), 'buffer contains the original')
    call assert_equal(['Read race', 'remote'], readfile(s:read_path), 'earlier hook installed replacement')
    call setline(2, 'local edit')
    call s:expect_error('write!', 'Source changed or cannot be verified')
    call assert_equal(['Read race', 'remote'], readfile(s:read_path), 'keep replacement on disk')
    call assert_equal(['Read race', 'local edit'], getline(1, '$'), 'keep local edits in the buffer')
    call assert_true(&modified)
    call assert_equal(s:read_path, expand('%:p'))

    call writefile(['Read race', 'before'], s:read_path)
    call s:expect_error('write!', 'Source changed or cannot be verified')
    call assert_equal(['Read race', 'before'], readfile(s:read_path), 'restoring bytes does not clear a read conflict')
    call assert_equal(['Read race', 'local edit'], getline(1, '$'))
    edit!
    call setline(2, 'reviewed')
    write
    call assert_equal(['Read race', 'reviewed'], readfile(s:read_path), 'reload re-establishes the saved state')
  elseif s:scenario ==# 'delete-replacement'
    for [title, bang] in [['Delete current', ''], ['Delete hidden', '!']]
      let path = s:dir . '/' . title . '.TXT'
      call writefile([title, 'before'], path)
      execute 'edit' fnameescape(path)
      let nr = bufnr('%')
      let replacement = [title, 'remote']
      call writefile(replacement, path)
      let expected_buffer = [title, 'before']
      if bang ==# '!'
        call setline(2, 'local edit')
        let expected_buffer[1] = 'local edit'
        enew
      endif
      let command = bang ==# '!' ? 'DeleteNote! ' . title : 'DeleteNote'
      call s:expect_error(command, 'Source changed or cannot be verified')
      call assert_equal(replacement, filereadable(path) ? readfile(path) : [], command . ' preserves replacement')
      call assert_true(bufloaded(nr), command . ' keeps buffer open')
      call assert_equal(expected_buffer, getbufline(nr, 1, '$'), command . ' keeps buffer contents')
      call assert_equal(bang ==# '!' ? 1 : 0, getbufvar(nr, '&modified'), command . ' keeps modified state')
    endfor
    if filereadable(path)
      execute 'buffer' nr
      edit!
      call assert_equal(replacement, getline(1, '$'), 'reload reads the replacement')
      DeleteNote
      call assert_false(filereadable(path), 'the reloaded note can be deleted')
    endif
    execute 'noautocmd edit' fnameescape(s:unverified_path)
    call s:expect_error('DeleteNote!', 'Source changed or cannot be verified')
    call assert_equal(['Unverified', 'body'], readfile(s:unverified_path))
  elseif s:scenario ==# 'restart'
    call assert_true(empty(glob(s:ignored_slug)), 'wildignore masks the saved slug in ordinary globbing')
    let titles = xolox#notes#get_titles(0)
    call assert_true(index(titles, s:title) >= 0, 'read title after restart')
    call assert_true(index(titles, 'Note Historique') >= 0, 'historical title after restart')
    call assert_true(index(titles, 'fichier / sans-titre') >= 0, 'fallback decodes --')
    call assert_true(index(titles, 'Literal--Title') >= 0, 'stored -- is literal')
    call assert_equal(1, count(titles, 'Ignored note'), 'catalog includes saved slug despite wildignore')
    call assert_equal(1, count(titles, '.Projet secret'), 'catalog includes saved dotfile once')
    call assert_true(index(titles, '.Note imbriquée') >= 0, 'catalog includes dotfiles in visible subdirectories')
    if has('unix')
      call assert_true(index(titles, 'Internal file') < 0, 'do not traverse hidden subdirectories')
    endif
    Note Ignored note
    call assert_equal(s:ignored_slug, expand('%:p'), 'reopen a slug masked by wildignore after restart')
    call assert_equal(['Ignored note', 'Saved body'], getline(1, '$'))
    Note .Projet secret
    call assert_equal(s:dotfile, expand('%:p'), 'reopen a saved dotfile after restart')
    call assert_equal(['.Projet secret', 'Private body'], getline(1, '$'))
    call assert_equal(s:ignore_patterns, &wildignore, 'do not change the editor option')
    call assert_true(index(xolox#notes#cmd_complete('Étude', 'Note Étude', 11), s:title) >= 0)
    execute 'Note' s:title
    call assert_equal(s:both_filename, expand('%:p'))
    call assert_equal([s:title, '@topic body'], getline(1, '$'), 'existing note not templated')
    execute 'edit note:' . fnameescape(s:title)
    call assert_equal(s:both_filename, expand('%:p'), 'note: protocol')
    enew
    call setline(1, ['Reference', 'Read Projet Étude', '/ Alpha here.'])
    call xolox#notes#set_filetype()
    call search('Étude', 'w')
    normal gf
    call assert_equal(s:both_filename, expand('%:p'), 'wrapped gf link')
    call assert_equal([s:title], get(xolox#notes#tags#load_index(), 'topic', []))
    ShowTaggedNotes
    call assert_true(search('Projet Étude / Alpha (last edited ', 'w') > 0)
    call assert_false(getline('.') =~# 'last edited unknown')
    bwipeout!
    Note fichier / sans-titre
    let s:fallback = s:dir . '/fichier--sans-titre.TXT'
    call assert_equal(s:fallback, expand('%:p'))
    call setline(2, 'Edited body without a title')
    write
    call assert_equal(s:fallback, expand('%:p'))
    call assert_equal(['', 'Edited body without a title'], readfile(s:fallback))
    call assert_equal(s:fallback, xolox#notes#path_for_title('fichier / sans-titre'))
    call s:expect_error('DeleteNote Duplicate', 'without a unique existing note')
    call assert_true(filereadable(s:dir . '/dup-one.TXT') && filereadable(s:dir . '/dup-two.TXT'))
    Note Note Historique
    call assert_equal(s:historical, expand('%:p'))
    call setline(2, 'historical path, new body')
    write
    call assert_equal(s:historical, expand('%:p'))
    call assert_false(filereadable(s:dir . '/note-historique.TXT'))
    if executable('cat')
      let g:notes_markdown_program = 'cat'
      let g:notes_html_template = s:root . '/export model'
      call writefile(['{{filename}}'], g:notes_html_template)
      NoteToHtml split
      call assert_equal(s:historical, getline(1), 'HTML reports actual filename')
      close
    endif
    call setline(1, 'Historique renommée')
    write!
    let s:renamed = s:dir . '/historique-renommée.TXT'
    call assert_equal(s:renamed, expand('%:p'))
    call assert_false(filereadable(s:historical))
    call assert_equal('', xolox#notes#path_for_title('Note Historique'))
    call assert_equal(s:renamed, xolox#notes#path_for_title('Historique renommée'))
    DeleteNote Historique renommée
    call assert_false(filereadable(s:renamed))
    call assert_true(filereadable(s:both_filename))
  elseif s:scenario ==# 'disabled-after'
    call assert_false(g:notes_slugify)
    call assert_true(filereadable(s:ignored_slug))
    call assert_true(index(xolox#notes#get_fnames(0), s:ignored_slug) < 0, 'legacy discovery still honors wildignore')
    if has('unix')
      call assert_true(index(xolox#notes#get_fnames(0), s:dotfile) < 0, 'legacy dotfile discovery remains unchanged')
    endif
    call assert_true(index(xolox#notes#get_titles(0), s:title) < 0, 'legacy lookup uses the filename')
    execute 'edit' fnameescape(s:both_filename)
    call assert_equal(s:title, getline(1))
    call assert_true(filereadable(s:both_filename), 'turning slug mode off does not rename files')
  else
    if index(['legacy', 'both'], s:scenario) >= 0
      call s:check_help()
    endif
    let expected = {
          \ 'legacy': 'Projet Étude %2f Alpha.TXT',
          \ 'inert': 'Projet Étude %2f Alpha.TXT',
          \ 'base': 'Projet-Étude-%2f-Alpha.TXT',
          \ 'lower': 'projet-étude-%2f-alpha.TXT',
          \ 'slash': 'Projet-Étude--Alpha.TXT',
          \ 'both': 'projet-étude--alpha.TXT'}
    execute 'Note' s:title
    call assert_equal(s:dir . '/' . expected[s:scenario], expand('%:p'))
    call assert_equal(s:title, getline(1))
    call assert_true(line('$') > 1, 'explicit title keeps the rest of the model')
    silent %delete _
    call setline(1, [s:title, '@topic body'])
    write
    call assert_equal([s:title, '@topic body'], readfile(s:dir . '/' . expected[s:scenario]))
    call assert_false(&modified)
    if s:scenario ==# 'both'
      let s:occupied_title = 'Projet-Étude--Alpha'
      call s:expect_error('Note ' . s:occupied_title, 'path already occupied')
      call s:expect_error('Note PROJET ÉTUDE / ALPHA', 'path already occupied')
      call assert_equal(s:both_filename, expand('%:p'), 'collision does not switch buffers')
      Note Autre note
      call setline(1, s:occupied_title)
      call s:expect_error('write!', 'path already occupied')
      bwipeout!
      Note Brouillon
      call writefile(['External note'], expand('%:p'))
      call s:expect_error('write!', 'path already occupied')
      call assert_equal(['External note'], readfile(expand('%:p')))
      Note Note Historique
      call setline(1, s:occupied_title)
      call s:expect_error('write!', 'path already occupied')
      call assert_equal(['Note Historique', 'Historical text'], readfile(s:historical))
      call assert_equal([s:title, '@topic body'], readfile(s:both_filename))
      call s:expect_error('Note! ' . s:occupied_title, 'path already occupied')
      IndexTaggedNotes
      call assert_equal([s:title], get(xolox#notes#tags#load_index(), 'topic', []))
      call assert_equal(["topic\tstale-legacy-entry"], readfile(g:notes_tagsindex))
      Note Temp note
      write
      let s:replaced = expand('%:p')
      call writefile(['External replacement'], s:replaced)
      call setline(2, 'Local edit')
      call s:expect_error('write!', 'Source changed or cannot be verified')
      enew
      call s:expect_error('Note Temp note', 'path already occupied')
      call s:expect_error('DeleteNote Temp note', 'without a unique existing note')
      call assert_equal(['External replacement'], readfile(s:replaced))
      Note Reprise
      silent %delete _
      call setline(1, ['Reprise', 'before'])
      write
      call setline(2, 'latest')
      write
      let s:reload = expand('%:p')
      call writefile(['Reprise', 'remote'], s:reload)
      call setline(2, 'uncommitted')
      call s:expect_error('write!', 'Source changed or cannot be verified')
      call assert_equal(['Reprise', 'remote'], readfile(s:reload))
      edit!
      call assert_equal(['Reprise', 'remote'], getline(1, '$'))
      call setline(2, 'reviewed')
      write
      call assert_equal(['Reprise', 'reviewed'], readfile(s:reload))
      Note Ignored note
      silent %delete _
      call setline(1, ['Ignored note', 'Saved body'])
      write
      call assert_equal(s:ignored_slug, expand('%:p'))
      call assert_equal(['Ignored note', 'Saved body'], readfile(s:ignored_slug))
      Note .Projet secret
      silent %delete _
      call setline(1, ['.Projet secret', 'Private body'])
      write
      call assert_equal(s:dotfile, expand('%:p'))
      call assert_equal(['.Projet secret', 'Private body'], readfile(s:dotfile))
    endif
  endif
catch
  call add(v:errors, v:exception . ' at ' . v:throwpoint)
endtry

if !empty(v:errors)
  for s:error in v:errors
    echomsg s:error
  endfor
  cquit
endif
qa!

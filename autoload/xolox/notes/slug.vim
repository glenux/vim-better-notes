" Filename encoding for slugified note titles.

function! xolox#notes#slug#encode(title, lowercase, slash) abort
  let slug = a:slash ? substitute(a:title, '\s*/\s*', '--', 'g') : a:title
  let slug = substitute(slug, '\s\+', '-', 'g')
  if a:lowercase
    let slug = tolower(slug)
  endif
  return xolox#misc#path#encode(slug)
endfunction

function! xolox#notes#slug#path(directory, title, suffix, lowercase, slash) abort
  let name = xolox#notes#slug#encode(a:title, a:lowercase, a:slash)
  if empty(name) || index(['.', '..'], name . a:suffix) >= 0
    return ''
  endif
  " Resolve the directory, not the destination: a link at the destination
  " must count as an occupied path, even if its target does not exist.
  return xolox#misc#path#merge(xolox#misc#path#absolute(a:directory), name . a:suffix)
endfunction

function! xolox#notes#slug#title(path, slash) abort
  let title = s:stored_title(a:path)
  if !empty(title)
    return title
  endif
  let fallback = xolox#notes#fname_to_title(a:path)
  " Interpret exactly two dashes, not a longer run. This is only a fallback,
  " not an inverse of encoding: a literal double dash can have the same slug.
  return a:slash ? substitute(fallback, '-\{2,}',
        \ '\=submatch(0) ==# "--" ? " / " : submatch(0)', 'g') : fallback
endfunction

function! s:stored_title(path) abort
  if filereadable(a:path)
    try
      let first_line = get(readfile(a:path, '', 1), 0, '')
      return xolox#misc#str#trim(first_line)
    catch /^Vim\%((\a\+)\)\=:E484:/
      " The file can disappear or become unreadable after filereadable().
    endtry
  endif
  return ''
endfunction

function! xolox#notes#slug#saved_state(path, title) abort
  return {'path': a:path, 'title': a:title, 'fingerprint': s:file_fingerprint(a:path)}
endfunction

function! xolox#notes#slug#confirm_read(start, title) abort
  " Keep the pre-read fingerprint, never adopt bytes read only after the load.
  " If the two observations differ, require a fresh read even if bytes revert.
  return {'path': a:start.path, 'title': a:title,
        \ 'fingerprint': s:source_changed(a:start) ? [] : a:start.fingerprint}
endfunction

function! s:file_fingerprint(path) abort
  if getftype(a:path) ==# 'file' && filereadable(a:path)
    try
      " Binary mode retains trailing newlines, CRs and embedded NULs.
      " Serialize the list so line separators cannot be confused with NULs.
      let contents = readfile(a:path, 'b')
      return [exists('*sha256') ? sha256(string(contents)) : contents]
    catch /^Vim\%((\a\+)\)\=:E484:/
      " Treat a failed read as unverifiable, not as an empty file.
    endtry
  endif
  return []
endfunction

function! s:source_changed(saved) abort
  let fingerprint = s:file_fingerprint(a:saved.path)
  return empty(fingerprint) || fingerprint !=# a:saved.fingerprint
endfunction

function! xolox#notes#slug#check_source(path, saved) abort
  if empty(a:saved) || a:saved.path !=# a:path || s:source_changed(a:saved)
    throw printf('notes.vim: Source changed or cannot be verified: %s. Compare before reloading.',
          \ string(a:path))
  endif
endfunction

function! xolox#notes#slug#check_new_path(title, path) abort
  call s:check_destination(a:title, a:path, 0, 0)
endfunction

function! s:check_destination(title, path, current_buffer, owns_destination) abort
  if empty(a:path)
    throw 'notes.vim: Invalid note title: ' . string(a:title)
  endif
  let kind = getftype(a:path)
  if (a:owns_destination && kind !=# '' && kind !=# 'file')
        \ || (!a:owns_destination && kind !=# '')
    throw s:occupied(a:title, a:path)
  endif
  for nr in range(1, bufnr('$'))
    if nr != a:current_buffer && (buflisted(nr) || bufloaded(nr))
      let name = bufname(nr)
      if !empty(name) && xolox#misc#path#equals(fnamemodify(name, ':p'), a:path)
        throw s:occupied(a:title, a:path)
      endif
    endif
  endfor
endfunction

function! s:occupied(title, path) abort
  return printf('notes.vim: Cannot use %s for %s: path already occupied.',
        \ string(a:path), string(a:title))
endfunction

function! xolox#notes#slug#write(title, proposed_path, saved, bang) abort
  " The caller supplies the saved state from the last read/write, or {} for
  " a draft. A file appearing at a draft's name is not its source.
  let current_buffer = bufnr('%')
  let source = expand('%:p')
  let saved = get(a:saved, 'path', '') ==# source ? a:saved : {}
  let owns_source = !empty(saved)
  let destination = owns_source && saved.title ==# a:title ? source : a:proposed_path
  let owns_destination = owns_source && source ==# destination
  if owns_source
    call xolox#notes#slug#check_source(source, saved)
  endif
  call s:check_destination(a:title, destination, current_buffer, owns_destination)
  execute 'doautocmd <nomodeline> BufWritePre' fnameescape(destination)
  if bufnr('%') != current_buffer || expand('%:p') !=# source
    throw 'notes.vim: Note buffer changed during BufWritePre.'
  endif
  if xolox#misc#str#trim(getline(1)) !=# a:title
    throw 'notes.vim: Note title changed during BufWritePre; retry the write.'
  endif
  if owns_source
    call xolox#notes#slug#check_source(source, saved)
  endif
  call s:check_destination(a:title, destination, current_buffer, owns_destination)

  " Do not forward the bang to a new path; Vim has its own overwrite check.
  if source ==# destination
    execute 'noautocmd write' . (owns_destination ? a:bang : '')
  else
    " :saveas changes the buffer name even when it fails to write.
    execute 'noautocmd keepalt write' fnameescape(destination)
    execute 'noautocmd keepalt file' fnameescape(destination)
    setlocal nomodified
  endif

  let source_kept = 0
  if owns_source && source !=# destination && getftype(source) !=# ''
    " Never unlink an alias or a source that changed during the write.
    let source_kept = s:source_changed(saved)
          \ || xolox#misc#path#equals(source, destination) || delete(source) != 0
  endif
  return {'path': destination, 'source_kept': source_kept}
endfunction

" Filename encoding for slugified note titles.

function! xolox#notes#slug#encode(title, lowercase) abort
  let slug = substitute(a:title, '\s\+', '-', 'g')
  if a:lowercase
    let slug = tolower(slug)
  endif
  return xolox#misc#path#encode(slug)
endfunction

" Run from the repository root with VIM_MISC_PATH set to the vim-misc checkout.
set nomodeline encoding=utf-8
if !filereadable($VIM_MISC_PATH . '/autoload/xolox/misc.vim')
  echoerr 'Set VIM_MISC_PATH to the vim-misc checkout'
  cquit
endif
execute 'set runtimepath^=' . fnameescape($VIM_MISC_PATH)
execute 'set runtimepath^=' . fnameescape(getcwd())

call assert_equal('', xolox#notes#slug#encode('', 0, 0), 'empty title')
call assert_equal('Projet-Alpha', xolox#notes#slug#encode("Projet  \tAlpha", 0, 0), 'runs of whitespace')
call assert_equal('Projet--Alpha', xolox#notes#slug#encode('Projet--Alpha', 0, 1), 'literal dashes')
call assert_equal('Projet-ÉTUDE', xolox#notes#slug#encode('Projet ÉTUDE', 0, 0), 'case preserved')
call assert_equal('projet-étude', xolox#notes#slug#encode('Projet ÉTUDE', 1, 0), 'case folded, not transliterated')
call assert_equal('Projet%2fAlpha%5cBeta%25', xolox#notes#slug#encode('Projet/Alpha\Beta%', 0, 0), 'path escaping')
call assert_equal('projet%2falpha%5cbeta%25', xolox#notes#slug#encode('Projet/Alpha\Beta%', 1, 0), 'path escaping with lowercase')
call assert_equal('Projet--Alpha', xolox#notes#slug#encode('Projet/Alpha', 0, 1), 'slash without whitespace')
call assert_equal('projet--étude-alpha', xolox#notes#slug#encode("Projet \t/  Étude Alpha", 1, 1), 'slash and lowercase')

if !empty(v:errors)
  for s:error in v:errors
    echomsg s:error
  endfor
  cquit
endif
qa!

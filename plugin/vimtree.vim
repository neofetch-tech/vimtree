" VimTree: a compact project explorer for classic Vim.
if exists('g:loaded_vimtree')
  finish
endif
let g:loaded_vimtree = 1

highlight default link VimTreeRoot Title
highlight default link VimTreeDirectory Directory
highlight default link VimTreeFile Normal

function! s:Key(path) abort
  let path = fnamemodify(a:path, ':p')
  let trimmed = substitute(path, '[\\/]\+$', '', '')
  return empty(trimmed) || trimmed =~? '^\a:$' ? path : trimmed
endfunction

function! s:ComparePaths(left, right) abort
  let left_dir = isdirectory(a:left)
  let right_dir = isdirectory(a:right)
  if left_dir != right_dir
    return left_dir ? -1 : 1
  endif
  let left_name = tolower(fnamemodify(a:left, ':t'))
  let right_name = tolower(fnamemodify(a:right, ':t'))
  return left_name ==# right_name ? 0 : (left_name <# right_name ? -1 : 1)
endfunction

function! s:AddNode(path, depth, ancestors, prefix, is_last, parent) abort
  let path = s:Key(a:path)
  let is_dir = isdirectory(path)
  let name = fnamemodify(path, ':t')
  if empty(name)
    let name = path
  endif
  let expanded = get(b:vimtree_expanded, path, 0)
  let ascii = get(g:, 'vimtree_ascii', 1)
  let marker = is_dir ? (expanded ? (ascii ? 'v ' : '▾ ') : (ascii ? '> ' : '▸ ')) : '  '
  let branch = a:depth == 0 ? '' : a:prefix . (a:is_last ? (ascii ? '`-- ' : '└── ') : (ascii ? '+-- ' : '├── '))
  call add(b:vimtree_lines, branch . marker . name)
  call add(b:vimtree_nodes, {'path': path, 'is_dir': is_dir, 'parent': a:parent, 'depth': a:depth})

  if !is_dir || !expanded || a:depth >= 30 || index(a:ancestors, path) >= 0
    return
  endif

  let children = glob(path . '/*', 0, 1) + glob(path . '/.*', 0, 1)
  let visible_children = []
  for child in children
    let child_name = fnamemodify(child, ':t')
    if child_name !=# '.' && child_name !=# '..'
      call add(visible_children, child)
    endif
  endfor
  call sort(visible_children, function('<SID>ComparePaths'))

  let next_ancestors = copy(a:ancestors) + [path]
  let next_prefix = a:depth == 0 ? '' : a:prefix . (a:is_last ? '    ' : (ascii ? '|   ' : '│   '))
  let child_index = 0
  for child in visible_children
    call s:AddNode(child, a:depth + 1, next_ancestors, next_prefix, child_index == len(visible_children) - 1, path)
    let child_index += 1
  endfor
endfunction

function! s:Render() abort
  let b:vimtree_lines = []
  let b:vimtree_nodes = []
  call s:AddNode(b:vimtree_root, 0, [], '', 1, '')

  setlocal modifiable
  call setline(1, b:vimtree_lines)
  if line('$') > len(b:vimtree_lines)
    execute (len(b:vimtree_lines) + 1) . ',$delete _'
  endif
  setlocal nomodifiable nomodified

  for match_id in get(b:, 'vimtree_match_ids', [])
    silent! call matchdelete(match_id)
  endfor
  let b:vimtree_match_ids = [matchadd('VimTreeRoot', '\%1l.*'), matchadd('VimTreeDirectory', '\%>1l[>v▸▾] .*$')]
endfunction

function! s:FindNode(path) abort
  for node_index in range(len(b:vimtree_nodes))
    if b:vimtree_nodes[node_index].path ==# a:path
      return node_index + 1
    endif
  endfor
  return 0
endfunction

function! s:OpenFile(path) abort
  wincmd p
  execute 'edit ' . fnameescape(a:path)
endfunction

function! s:OpenNode() abort
  let node_index = line('.')
  if node_index < 1 || node_index > len(b:vimtree_nodes)
    return
  endif
  let node = b:vimtree_nodes[node_index - 1]
  if node.is_dir
    let b:vimtree_expanded[node.path] = !get(b:vimtree_expanded, node.path, 0)
    call s:Render()
    call cursor(min([node_index, line('$')]), 1)
  else
    call s:OpenFile(node.path)
  endif
endfunction

function! s:RightNode() abort
  let node_index = line('.')
  if node_index < 1 || node_index > len(b:vimtree_nodes)
    return
  endif
  let node = b:vimtree_nodes[node_index - 1]
  if !node.is_dir
    call s:OpenFile(node.path)
  elseif !get(b:vimtree_expanded, node.path, 0)
    let b:vimtree_expanded[node.path] = 1
    call s:Render()
    call cursor(node_index, 1)
  elseif node_index < len(b:vimtree_nodes) && b:vimtree_nodes[node_index].parent ==# node.path
    call cursor(node_index + 1, 1)
  endif
endfunction

function! s:LeftNode() abort
  let node_index = line('.')
  if node_index < 1 || node_index > len(b:vimtree_nodes)
    return
  endif
  let node = b:vimtree_nodes[node_index - 1]
  if node.is_dir && get(b:vimtree_expanded, node.path, 0)
    let b:vimtree_expanded[node.path] = 0
    call s:Render()
    call cursor(min([node_index, line('$')]), 1)
  elseif !empty(node.parent)
    let parent_index = s:FindNode(node.parent)
    if parent_index > 0
      call cursor(parent_index, 1)
    endif
  endif
endfunction

function! s:Refresh() abort
  call s:Render()
endfunction

function! s:ProjectRoot(start) abort
  let start = s:Key(a:start)
  let current = start
  let markers = ['.git', '.hg', 'package.json', 'pyproject.toml', 'Cargo.toml', 'go.mod', 'composer.json', 'pom.xml', 'Makefile']
  while isdirectory(current)
    for marker in markers
      let candidate = current . '/' . marker
      if isdirectory(candidate) || filereadable(candidate)
        return current
      endif
    endfor
    let parent = fnamemodify(current, ':h')
    if parent ==# current
      break
    endif
    let current = parent
  endwhile
  return start
endfunction

function! s:StartupRoot() abort
  let start = getcwd()
  if argc() > 0
    let target = argv(0)
    if isdirectory(target)
      let start = target
    elseif filereadable(target)
      let start = fnamemodify(target, ':p:h')
    endif
  endif
  return s:ProjectRoot(start)
endfunction

function! s:FindTreeWindow() abort
  for win in range(1, winnr('$'))
    if getbufvar(winbufnr(win), 'vimtree', 0)
      return win
    endif
  endfor
  return 0
endfunction

function! s:SetupTree(root) abort
  let b:vimtree = 1
  let b:vimtree_root = s:Key(a:root)
  let b:vimtree_expanded = {}
  let b:vimtree_expanded[b:vimtree_root] = 1
  let b:vimtree_lines = []
  let b:vimtree_nodes = []
  setlocal buftype=nofile bufhidden=wipe noswapfile
  setlocal nobuflisted nowrap nospell
  setlocal nonumber norelativenumber cursorline
  setlocal foldcolumn=0 winfixwidth
  setlocal filetype=vimtree
  nnoremap <silent><buffer> <CR> :call <SID>OpenNode()<CR>
  nnoremap <silent><buffer> o :call <SID>OpenNode()<CR>
  nnoremap <silent><buffer> l :call <SID>RightNode()<CR>
  nnoremap <silent><buffer> h :call <SID>LeftNode()<CR>
  nnoremap <silent><buffer> r :call <SID>Refresh()<CR>
  nnoremap <silent><buffer> q :close<CR>
  call s:Render()
  if bufname('%') !=# '[VimTree]'
    execute 'file ' . fnameescape('[VimTree]')
  endif
  setlocal nomodified
endfunction

function! s:Toggle(root) abort
  let tree_window = s:FindTreeWindow()
  if tree_window
    if empty(a:root)
      execute tree_window . 'wincmd c'
      return
    endif
    let root = s:Key(a:root)
    if !isdirectory(root)
      echoerr 'VimTree: not a directory: ' . root
      return
    endif
    execute tree_window . 'wincmd w'
    call s:SetupTree(root)
    return
  endif

  let root = empty(a:root) ? getcwd() : s:Key(a:root)
  if !isdirectory(root)
    echoerr 'VimTree: not a directory: ' . root
    return
  endif
  let width = max([20, get(g:, 'vimtree_width', 32)])
  execute 'topleft ' . width . 'vnew'
  call s:SetupTree(root)
endfunction

function! s:OpenAtStartup() abort
  if get(g:, 'vimtree_open_on_start', 1)
    call s:Toggle(s:StartupRoot())
  endif
endfunction

command! -nargs=? -complete=dir VimTree call <SID>Toggle(<q-args>)
nnoremap <silent> <C-B> :VimTree<CR>

augroup VimTreeStartup
  autocmd!
  autocmd VimEnter * call <SID>OpenAtStartup()
augroup END

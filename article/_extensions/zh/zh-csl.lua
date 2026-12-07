-- zh-csl.lua —— 参考文献样式（GB/T 7714）切换，对所有 zh-* 格式生效。
--
-- 顶层元数据 `zh-csl`：
--   numeric           GB/T 7714—2025 顺序编码（默认，未设置时使用）
--   author-date       GB/T 7714—2025 著者-出版年
--   numeric-2015      GB/T 7714—2015 顺序编码
--   author-date-2015  GB/T 7714—2015 著者-出版年
--   <相对路径>.csl     项目内自定义 CSL 文件（相对项目根目录）
--
-- 优先级：zh-csl > 用户 meta.csl > 默认 numeric。
-- 扩展目录由 PANDOC_SCRIPT_FILE 推出（兼容 _extensions/zh 与
-- _extensions/<org>/zh 两种安装形态）。
--
-- 生效方式：
--   docx/html/revealjs 写 meta.csl（pandoc citeproc 读它；必须在
--     pre-render 阶段修改，post-render 已晚于 citeproc）。
--   typst 追加 `#set bibliography(style: "/<项目相对路径>")` 到
--     header-includes（root-absolute 正斜杠形式，绕开 Quarto 把
--     meta.csl 拼成反斜杠导致 "path must not contain a backslash" 的
--     Windows bug），并把 meta.csl 写为正斜杠绝对路径——citeproc 需要它
--     （正斜杠路径 Quarto 写进 .typ 也不会触发反斜杠 bug）。

local IS_TYPST = FORMAT:match("typst") ~= nil

local STYLES = {
  ["numeric"] = "chinese-gb7714-2025-numeric.csl",
  ["author-date"] = "chinese-gb7714-2025-author-date.csl",
  ["numeric-2015"] = "chinese-gb7714-2015-numeric.csl",
  ["author-date-2015"] = "chinese-gb7714-2015-author-date.csl",
}

local function script_dir()
  return pandoc.path.directory(PANDOC_SCRIPT_FILE)
end

-- 项目根目录：正常渲染取 quarto.project.directory；脱离项目时退回
-- 输入文件所在目录
local function project_root()
  if quarto and quarto.project and quarto.project.directory then
    return quarto.project.directory
  end
  local inputs = PANDOC_STATE.input_files
  if inputs and #inputs > 0 then
    return pandoc.path.directory(inputs[1])
  end
  return "."
end

-- 文件路径 -> typst 项目根绝对形式 "/a/b/c"（统一正斜杠）
local function typst_rooted(p)
  local root = project_root()
  local abs = pandoc.path.is_absolute(p) and p or pandoc.path.join({ root, p })
  local rel = pandoc.path.make_relative(abs, root)
  return "/" .. rel:gsub("\\", "/")
end

-- 追加到 meta["header-includes"]，保留用户已有内容
local function append_header_include(meta, format, code)
  local item = pandoc.MetaBlocks({ pandoc.RawBlock(format, code) })
  local hi = meta["header-includes"]
  if hi == nil then
    meta["header-includes"] = pandoc.MetaList({ item })
  else
    if hi.t ~= "MetaList" then
      hi = pandoc.MetaList({ hi })
    end
    hi:insert(item)
    meta["header-includes"] = hi
  end
end

local function Pandoc(doc)
  local meta = doc.meta
  local choice = meta["zh-csl"] and pandoc.utils.stringify(meta["zh-csl"]) or nil

  local csl -- 最终使用的样式文件路径（格式各自的语义）
  if choice then
    if choice:match("%.csl$") then
      csl = choice
    else
      local fname = STYLES[choice]
      if not fname then
        error("zh-csl: 未知值 '" .. choice ..
              "'（可用 numeric/author-date/numeric-2015/author-date-2015 或 .csl 路径）")
      end
      csl = pandoc.path.join({ script_dir(), fname })
    end
  elseif meta.csl then
    csl = pandoc.utils.stringify(meta.csl)
  else
    csl = pandoc.path.join({ script_dir(), STYLES.numeric })
  end

  if IS_TYPST then
    append_header_include(meta, "typst",
      '#set bibliography(style: "' .. typst_rooted(csl) .. '")')
    -- meta.csl 保留给 citeproc；统一为正斜杠绝对路径，避免 Quarto 写
    -- 进 .typ 时触发 Windows "path must not contain a backslash" bug
    local abs = pandoc.path.is_absolute(csl) and csl
      or pandoc.path.join({ project_root(), csl })
    meta.csl = abs:gsub("\\", "/")
  else
    meta.csl = csl
  end
  doc.meta = meta
  return doc
end

return { { Pandoc = Pandoc } }

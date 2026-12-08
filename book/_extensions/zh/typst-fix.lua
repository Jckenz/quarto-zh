-- typst-fix.lua —— typst 输出的表格修正（与 docx-fix.lua 的 Table 规则一致）
--
--   有表头的表格是数据表格：列宽全部默认（ColWidthDefault）时按版心等分
--   （1/n，pandoc 据此生成满宽列），使三线表铺满版心而非挤在中间；
--   没写对齐方式的列居中。
--
-- 由 _extension.yml 注册为 zh-typst 的 post-render 过滤器，只对 typst 生效。

if not FORMAT:match("typst") then return {} end

local function Table(tbl)
  if #tbl.head.rows == 0 then return nil end
  local n, auto = #tbl.colspecs, true
  for _, spec in ipairs(tbl.colspecs) do
    if type(spec[2]) == "number" and spec[2] > 0 then auto = false end
  end
  for i, spec in ipairs(tbl.colspecs) do
    local align = spec[1] == "AlignDefault" and "AlignCenter" or spec[1]
    tbl.colspecs[i] = { align, auto and (1 / n) or spec[2] }
  end
  return tbl
end

-- 书籍（crossref.chapters）里每个一级标题另起一页（GB/T 7713.1—2025
-- 5.3.1）。直接往 .typ 里写顶层 #pagebreak——放在 heading 的 show 规则里
-- 会被 #outline 目录当成容器内分页而报错；weak 分页符在页首不再分页，
-- 目录后的第一章不会多出空白页；单篇文章不受影响。
local function chapter_breaks(doc)
  local cr = doc.meta["crossref"]
  local is_book = cr ~= nil
    and pandoc.utils.stringify(cr["chapters"] or "") == "true"
  if not is_book then return end
  local out = pandoc.Blocks({})
  for _, blk in ipairs(doc.blocks) do
    if blk.t == "Header" and blk.level == 1 then
      out:insert(pandoc.RawBlock("typst", "#pagebreak(weak: true)"))
    end
    out:insert(blk)
  end
  doc.blocks = out
  return doc
end

return { { Pandoc = chapter_breaks }, { Table = Table } }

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

return { { Table = Table } }

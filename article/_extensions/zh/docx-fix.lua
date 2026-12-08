-- docx-fix.lua —— 修正 Quarto 输出 Word 时的几处通用缺陷
--
--   1. 图、表被包在 1×1 的容器表格里 -> 拆开，题注改用 Image Caption / Table Caption 样式
--   2. 数据表格没有边框              -> 套用参考文档里的 ThreeLine 表格样式（三线表），
--                                     单元格内容套 Table Text 段落样式（五号、单倍行距）
--   3. 行内公式编号使显示公式变小     -> 无边框 1×3 表格：DisplayMath 居中、编号右对齐
--   4. 并排子图（layout-ncol）上下排列 -> 每行一张表 -> 合并为一张无边框多列表格
--
-- 用法：由 _extensions/zh/_extension.yml 注册为 zh-docx 的 post-render
-- 过滤器，项目/文档无需再登记。只对 docx 输出生效。
--
-- 依赖参考文档（_extensions/zh/reference-*.docx）里的 ThreeLine、Table Text、
-- Borderless Table、Captioned Figure 样式——用 Word 打开该文件直接改样式即可，
-- 但样式名字必须保留，否则对应修正失效。
-- 1、3、4 三项依赖 Quarto 的内部结构（已在 1.11 验证）；Quarto 官方修复后，
-- 对应部分不再匹配，自动不生效。

if not FORMAT:match("docx") then return {} end

-- 版心宽度（英寸）：A4 11906twips - 左右边距各 1417twips ≈ 6.3in，
-- 留 0.1in 给单元格边距
local TEXT_WIDTH_IN = 6.2

local function styled(blocks, style)
  return pandoc.Div(blocks, pandoc.Attr("", {}, { ["custom-style"] = style }))
end

-- 1×1、无表头、里面只有一个带 id 的 Div：这是 Quarto 给图表加的容器
local function wrapper_div(tbl)
  if #tbl.head.rows > 0 or #tbl.bodies ~= 1 then return nil end
  local rows = tbl.bodies[1].body
  if #rows ~= 1 or #rows[1].cells ~= 1 then return nil end
  local c = rows[1].cells[1].contents
  if #c ~= 1 or c[1].t ~= "Div" or c[1].identifier == "" then return nil end
  return c[1]
end

-- Quarto 的题注段落以一段写死样式的原始 XML 开头
local function is_caption(blk)
  if blk.t ~= "Para" or #blk.content == 0 then return false end
  local first = blk.content[1]
  return first.t == "RawInline" and first.format == "openxml"
    and first.text:find("ImageCaption", 1, true) ~= nil
end

local function is_blank(blk)
  return blk.t == "Para" and pandoc.utils.stringify(blk):match("^[%s\u{a0}]*$") ~= nil
end

local function is_data_table(blk)
  return blk.t == "Table" and blk.attributes["custom-style"] == "ThreeLine"
end

local function has_data_table(div)
  for _, blk in ipairs(div.content) do
    if is_data_table(blk) then return true end
  end
  return false
end

-- 多子图浮动体（layout-ncol 等）不套 1×1 容器：Div#fig-x 直接在正文流里，
-- 总题注是其直接子段落，同样套用题注样式（子图题注仍在内层 1×1 容器里处理）
local function float_caption(div)
  if not div.identifier:match("^fig%-") and not div.identifier:match("^tbl%-") then
    return nil
  end
  local cap_style = div.identifier:match("^tbl%-") and "Table Caption" or "Image Caption"
  local changed = false
  local out = pandoc.Blocks({})
  for _, blk in ipairs(div.content) do
    if is_caption(blk) then
      blk.content:remove(1)
      out:insert(styled({ blk }, cap_style))
      changed = true
    else
      out:insert(blk)
    end
  end
  if not changed then return nil end
  div.content = out
  return div
end

-- 表格样式管不了表后间距：三线表后面补一个空段落，与正文隔开
local function spacer()
  return pandoc.Para({ pandoc.Str("\u{a0}") })
end

local function unwrap(div)
  local out = pandoc.Blocks({})
  local cap_style = div.identifier:match("^tbl%-") and "Table Caption" or "Image Caption"
  for _, blk in ipairs(div.content) do
    if is_blank(blk) then
      -- 丢弃：表后的空段落统一由外层补
    elseif is_caption(blk) then
      blk.content:remove(1)
      out:insert(styled({ blk }, cap_style))
    elseif blk.t == "Plain" and #blk.content == 1 and blk.content[1].t == "Image" then
      out:insert(styled({ pandoc.Para(blk.content) }, "Captioned Figure"))
    else
      out:insert(blk)
    end
  end
  div.content = out
  return div
end

-- 无边框表格（Borderless Table 样式）：columns 为 {AlignDefault|AlignRight, 宽度比例}
local function borderless_table(colspecs, rows)
  local prow = {}
  for _, cells in ipairs(rows) do
    local pcells = {}
    for _, cell in ipairs(cells) do
      pcells[#pcells + 1] = cell
    end
    while #pcells < #colspecs do
      pcells[#pcells + 1] = pandoc.Cell(pandoc.Blocks({}))
    end
    prow[#prow + 1] = pandoc.Row(pcells)
  end
  local tbl = pandoc.Table(
    { long = pandoc.Blocks({}) },
    colspecs,
    pandoc.TableHead({}),
    { pandoc.TableBody(prow) },
    pandoc.TableFoot({}))
  tbl.attributes["custom-style"] = "BorderlessTable"
  return tbl
end

-- 带编号的公式：Para[ Span#eq-x[ DisplayMath "公式 \qquad(编号)" ] ]
-- 改为无边框 1×3 表格（15%/70%/15%）：中间格放 DisplayMath（oMathPara 居中），
-- 右格放编号右对齐；Span#eq-x 保留在中间格，交叉引用书签不受影响。
local function equation(blk)
  if blk.t ~= "Para" or #blk.content ~= 1 then return nil end
  local span = blk.content[1]
  if span.t ~= "Span" or not span.identifier:match("^eq%-") or #span.content ~= 1 then return nil end
  local m = span.content[1]
  if m.t ~= "Math" then return nil end
  local body, num = m.text:match("^%s*(.-)%s*\\qquad%((.-)%)%s*$")
  if not body then return nil end
  span.content = { pandoc.Math("DisplayMath", body) }
  -- 单元格段落统一用 Equation 样式（无首行缩进），防止 pandoc 给首段
  -- 指派 FirstParagraph 带来缩进而使公式偏移
  local function eqcell(blocks)
    return pandoc.Cell(pandoc.Blocks({ styled(blocks, "Equation") }))
  end
  return borderless_table(
    { { "AlignDefault", 0.15 }, { "AlignDefault", 0.70 }, { "AlignRight", 0.15 } },
    { {
      eqcell(pandoc.Blocks({})),
      eqcell(pandoc.Blocks({ pandoc.Para({ span }) })),
      eqcell(pandoc.Blocks({ pandoc.Para({ pandoc.Str("(" .. num .. ")") }) })),
    } })
end

-- 单元格内容里有 quarto-layout-cell-subref Div 的，是并排子图单元格
local function is_subref_cell(cell)
  for _, b in ipairs(cell.contents) do
    if b.t == "Div" and b.classes and b.classes:includes("quarto-layout-cell-subref") then
      return true
    end
  end
  return false
end

-- 递归把单元格里所有图片宽度设为 w（Div:walk 不下钻嵌套 Div，手写递归）
local function set_img_width(blocks, w)
  for _, b in ipairs(blocks) do
    if b.t == "Para" or b.t == "Plain" then
      for _, i in ipairs(b.content) do
        if i.t == "Image" then i.attributes.width = w end
      end
    elseif b.content then
      set_img_width(b.content, w)
    end
  end
end

-- Quarto 把 layout-ncol 的子图拆成「每行一张表 + framePr 占位段」，
-- 本函数把 fig- 浮动体里所有子图单元格合并成一张无边框多列表格（最多 3 列），
-- 总题注仍在表格下方（Image Caption 样式已由 float_caption 处理）。
local function merge_subfigs(div)
  if not (div.identifier or ""):match("^fig%-") then return end
  local cells, consumed = {}, {}
  local last_tbl = 0
  for i, blk in ipairs(div.content) do
    if blk.t == "Table" then
      local found = false
      for _, body in ipairs(blk.bodies) do
        for _, row in ipairs(body.body) do
          for _, cell in ipairs(row.cells) do
            if is_subref_cell(cell) then
              cells[#cells + 1] = cell
              found = true
            end
          end
        end
      end
      if found then consumed[i] = true; last_tbl = i end
    elseif last_tbl > 0 and (
        (blk.t == "RawBlock" and blk.format == "openxml" and blk.text:find("framePr", 1, true))
        or is_blank(blk)) then
      consumed[i] = true -- 行与行之间的占位，连同被合并的表一起去掉
    end
  end
  if #cells < 2 then return end
  local ncol = math.min(#cells, 3)
  -- 图片宽度适配列宽
  local w = string.format("%.2fin", TEXT_WIDTH_IN / ncol)
  for _, cell in ipairs(cells) do
    set_img_width(cell.contents, w)
  end
  local colspecs = {}
  for c = 1, ncol do colspecs[c] = { "AlignDefault", 1 / ncol } end
  local rows = {}
  for r = 1, #cells, ncol do
    local row = {}
    for c = r, math.min(r + ncol - 1, #cells) do row[#row + 1] = cells[c] end
    rows[#rows + 1] = row
  end
  local merged = borderless_table(colspecs, rows)
  local out = pandoc.Blocks({})
  local inserted = false
  for i, blk in ipairs(div.content) do
    if consumed[i] then
      if not inserted then out:insert(merged); inserted = true end
    else
      out:insert(blk)
    end
  end
  div.content = out
end

local function Blocks(blocks)
  local out = pandoc.Blocks({})
  local after_wrapper = false
  for _, blk in ipairs(blocks) do
    local div = blk.t == "Table" and wrapper_div(blk) or nil
    if div then
      out:insert(unwrap(div))
      if has_data_table(div) then out:insert(spacer()) end
      after_wrapper = true
    elseif after_wrapper and is_blank(blk) then
      after_wrapper = false          -- Quarto 在容器后面放的占位空段落，去掉
    else
      after_wrapper = false
      if blk.t == "Div" then
        blk = float_caption(blk) or blk
        merge_subfigs(blk)
      end
      out:insert(equation(blk) or blk)
      if is_data_table(blk) then out:insert(spacer()) end
    end
  end
  return out
end

-- 有表头的表格是数据表格：三线表样式；没写列宽时按版心宽度等分，
-- 没写对齐方式的列居中；单元格内容套 Table Text（五号、单倍行距），
-- 对齐仍由列对齐方式决定（Table Text 不指定 jc）
local function table_text(cell)
  local inner = pandoc.Blocks({})
  for _, b in ipairs(cell.contents) do
    if b.t == "Plain" then
      inner:insert(pandoc.Para(b.content)) -- custom-style 只作用于 Para
    else
      inner:insert(b)
    end
  end
  cell.contents = pandoc.Blocks({ styled(inner, "Table Text") })
  return cell
end

local function Table(tbl)
  if #tbl.head.rows == 0 then return nil end
  tbl.attributes["custom-style"] = "ThreeLine"
  for _, row in ipairs(tbl.head.rows) do
    for i, cell in ipairs(row.cells) do row.cells[i] = table_text(cell) end
  end
  for _, body in ipairs(tbl.bodies) do
    for _, row in ipairs(body.body) do
      for i, cell in ipairs(row.cells) do row.cells[i] = table_text(cell) end
    end
  end
  local n, auto = #tbl.colspecs, true
  for _, spec in ipairs(tbl.colspecs) do
    if spec[2] ~= nil then auto = false end
  end
  for i, spec in ipairs(tbl.colspecs) do
    local align = spec[1] == "AlignDefault" and "AlignCenter" or spec[1]
    tbl.colspecs[i] = { align, auto and (1 / n) or spec[2] }
  end
  return tbl
end

-- 书籍（crossref.chapters）里每个一级标题另起一页（GB/T 7713.1—2025
-- 5.3.1）；单篇文章不受影响
local function chapter_breaks(doc)
  local cr = doc.meta["crossref"]
  local is_book = cr ~= nil
    and pandoc.utils.stringify(cr["chapters"] or "") == "true"
  if not is_book then return end
  local out = pandoc.Blocks({})
  for _, blk in ipairs(doc.blocks) do
    if blk.t == "Header" and blk.level == 1 then
      out:insert(pandoc.RawBlock(
        "openxml", '<w:p><w:r><w:br w:type="page"/></w:r></w:p>'))
    end
    out:insert(blk)
  end
  doc.blocks = out
  return doc
end

return {
  { Pandoc = chapter_breaks },
  { Table = Table },
  { Blocks = Blocks },
}

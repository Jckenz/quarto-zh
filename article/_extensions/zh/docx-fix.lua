-- docx-fix.lua —— 修正 Quarto 输出 Word 时的三处通用缺陷
--
--   1. 图、表被包在 1×1 的容器表格里 -> 拆开，题注改用 Image Caption / Table Caption 样式
--   2. 数据表格没有边框              -> 套用参考文档里的 ThreeLine 表格样式（三线表）
--   3. 公式编号挤在公式对象内部       -> 公式居中、编号右对齐（Equation 段落样式的制表位）
--
-- 用法：由 _extensions/zh/_extension.yml 注册为 zh-docx 的 post-render
-- 过滤器，项目/文档无需再登记。只对 docx 输出生效。
--
-- 依赖参考文档（_extensions/zh/reference-*.docx）里的 ThreeLine、Equation、
-- Captioned Figure 样式——用 Word 打开该文件直接改样式即可，但三个样式
-- 名字必须保留，否则对应修正失效。
-- 1、3 两项依赖 Quarto 的内部结构（已在 1.11 验证）；Quarto 官方修复后，
-- 对应部分不再匹配，自动不生效。

if not FORMAT:match("docx") then return {} end

local TAB = pandoc.RawInline("openxml", "<w:r><w:tab/></w:r>")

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

-- 带编号的公式：Para[ Span#eq-x[ DisplayMath "公式 \qquad(编号)" ] ]
local function equation(blk)
  if blk.t ~= "Para" or #blk.content ~= 1 then return nil end
  local span = blk.content[1]
  if span.t ~= "Span" or not span.identifier:match("^eq%-") or #span.content ~= 1 then return nil end
  local m = span.content[1]
  if m.t ~= "Math" then return nil end
  local body, num = m.text:match("^%s*(.-)%s*\\qquad%((.-)%)%s*$")
  if not body then return nil end
  span.content = { pandoc.Math("InlineMath", "\\displaystyle " .. body) }
  return styled({ pandoc.Para({ TAB, span, TAB, pandoc.Str("(" .. num .. ")") }) }, "Equation")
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
      if blk.t == "Div" then blk = float_caption(blk) or blk end
      out:insert(equation(blk) or blk)
      if is_data_table(blk) then out:insert(spacer()) end
    end
  end
  return out
end

-- 有表头的表格是数据表格：三线表样式；没写列宽时按版心宽度等分，
-- 没写对齐方式的列居中
local function Table(tbl)
  if #tbl.head.rows == 0 then return nil end
  tbl.attributes["custom-style"] = "ThreeLine"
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

return {
  { Table = Table },
  { Blocks = Blocks },
}

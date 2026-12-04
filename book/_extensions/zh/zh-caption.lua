-- zh-caption.lua —— 中文题注/引用修正（由 _extension.yml 为所有 zh-* 格式注册）
--
--   1. 题注分隔符：各校学位论文写作指南（依据 GB/T 7713.1 编写，如清华、
--      北大）要求「图 1」+ 一个汉字符宽度空格 + 图题。配合
--      crossref.title-delim: "　" 使用：Quarto 在 title-delim 之后总会
--      再补一个半角空格（main.lua 中 tappend(titleDelim()) 后 insert
--      pandoc.Space()），本过滤器把这个多余的半角空格删掉。
--   2. 公式引用（docx/html）：正文 `@eq-x` 渲染为「式 N」，改为全角括号
--      「式（N）」；book 中带章号时 Quarto 生成「式 2.1」→「式（2.1）」；
--      `[-@eq-x]` 抑制前缀时只出「（N）」。
--      图/表引用不动。typst 输出由 typst-template.typ 的 show ref 规则
--      处理（此时 AST 中的 ref 还未展开为文本，本过滤器跳过）。
--
-- 用法：由 _extensions/zh/_extension.yml 按格式注册为 post-render 过滤器，
-- 项目/文档无需再登记。

local IS_TYPST = FORMAT:match("typst") ~= nil

-- 1) Inlines 中紧跟在「以 U+3000 结尾的 Str」后面的 Space 删除。
--    U+3000 只由 title-delim 产生，不影响正文其他内容。
local function Inlines(inlines)
  for i = #inlines, 2, -1 do
    if inlines[i].t == "Space" then
      local prev = inlines[i - 1]
      if prev.t == "Str" and prev.text:match("\u{3000}$") then
        inlines:remove(i)
      end
    end
  end
  return inlines
end

-- 2) 链接目标 #eq-* 且文本为 Quarto 的「式 N」形式 -> 「式（N）」；
--    [-@eq-x] 抑制前缀时文本只有编号 -> 只出「（N）」
local function Link(link)
  if IS_TYPST then return nil end
  if not link.target:match("^#eq%-") then return nil end
  local txt = pandoc.utils.stringify(link.content)
  local text
  local num = txt:match("式[%s\u{a0}]*([%u%d%.]+)%s*$")
  if num then
    text = "式（" .. num .. "）"
  else
    num = txt:match("^[%s\u{a0}]*([%u%d%.]+)[%s\u{a0}]*$")
    if num then
      text = "（" .. num .. "）"
    end
  end
  if not num then return nil end
  link.content = pandoc.Inlines({ pandoc.Str(text) })
  return link
end

return { { Inlines = Inlines, Link = Link } }

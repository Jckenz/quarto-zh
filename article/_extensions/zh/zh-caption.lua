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
--      book 的 html 中本过滤器看到的还是未解析文本「式 eq-标签」
--      （编号由 Quarto 事后再回填）：把文本改写成「式（eq-标签）」，
--      Quarto 回填编号后即得「式（2.1）/式（B.1）」。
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
  -- book 中跨章引用目标是 "ch01.html#eq-x" 这类，统一按含 #eq- 判定
  if not link.target:match("#eq%-") then return nil end
  local txt = pandoc.utils.stringify(link.content)
  local text
  -- book 的 html：编号尚未解析，链接内容是 [Str 式][Space][Span 标签]，
  -- 编号由 Quarto 事后回填进 Span。保留 Span、只在外侧补全角括号，
  -- 回填后即得「式（2.1）/式（B.1）」；[-@eq-x] 抑制前缀时内容只有 Span。
  if #link.content >= 1 and link.content[#link.content].t == "Span"
      and link.content[#link.content].identifier == "" then
    local last = pandoc.utils.stringify({ link.content[#link.content] })
    if last:match("^%a+%-[%w%-_]+$") then
      local has_shi = pandoc.utils.stringify(link.content):match("^[%s\u{a0}]*式")
      local inner = { link.content[#link.content] }
      link.content = has_shi
        and pandoc.Inlines({ pandoc.Str("式（"), inner[1], pandoc.Str("）") })
        or  pandoc.Inlines({ pandoc.Str("（"), inner[1], pandoc.Str("）") })
      return link
    end
  end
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

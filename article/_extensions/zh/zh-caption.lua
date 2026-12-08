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

-- 2) 章节/小节引用（docx/html）：Quarto 的 zh-Hans 前缀渲染为
--    「章节 3」「小节 1.1」，改为「第 3 章」「第 1.1 节」；
--    附录引用（「附录 A」）已经是目标形式，不动。
--    book 的 html 中编号由 Quarto 事后回填进 quarto-unresolved-ref
--    Span，前缀一并注入（包装会得到「第 章节 3 章」）；需先查
--    .quarto/xref 索引判定层级，再给 Span 加 ref-noprefix 类抑制前缀，
--    外侧补「第…章/节」，回填后即得「第 3 章」。

-- 从 .quarto/xref/ 建立 key -> {chapter, appendix} 索引（惰性加载一次）。
local xref_index
local function load_xref_index()
  if xref_index ~= nil then return xref_index end
  xref_index = {}
  local bases = { ".quarto/xref" }
  local ok, cwd = pcall(pandoc.system.get_working_directory)
  if ok and cwd then table.insert(bases, cwd .. "/.quarto/xref") end
  for _, base in ipairs(bases) do
    local okl, files = pcall(pandoc.system.list_directory, base)
    if okl and files then
      for _, f in ipairs(files) do
        if f ~= "INDEX" then
          local fh = io.open(base .. "/" .. f, "rb")
          if fh then
            local data = fh:read("*a")
            fh:close()
            local okj, j = pcall(pandoc.json.decode, data)
            if okj and type(j) == "table" and j.entries then
              local appendix = j.options
                and j.options["chapters-appendix"] == true
              for _, e in ipairs(j.entries) do
                local depth = 0
                if e.order and e.order.section then
                  for _, n in ipairs(e.order.section) do
                    if n ~= 0 then depth = depth + 1 end
                  end
                end
                xref_index[e.key] = {
                  chapter = depth <= 1,
                  appendix = appendix,
                }
              end
            end
          end
        end
      end
      break
    end
  end
  return xref_index
end

local function sec_link(link)
  if IS_TYPST then return nil end
  if not link.target:match("#sec%-") then return nil end
  -- book 的 html：链接内容是单个 quarto-unresolved-ref Span（标签文本），
  -- 或 [Str 前缀][Space][Span 标签]；编号与前缀均由 Quarto 事后回填。
  if #link.content >= 1 and link.content[#link.content].t == "Span"
      and link.content[#link.content].classes:includes("quarto-unresolved-ref") then
    local span = link.content[#link.content]
    local key = pandoc.utils.stringify({ span })
    -- 形如 [Str 前缀][Space][Span] 时以前缀文字判定
    local head = nil
    if #link.content > 1 then
      local before = {}
      for i = 1, #link.content - 1 do before[#before + 1] = link.content[i] end
      head = pandoc.utils.stringify(before):gsub("%s+$", "")
    end
    local chapter
    if head and head ~= "" then
      if head == "附录" then return nil end
      chapter = head == "章节"
    else
      local info = load_xref_index()[key]
      if info == nil then return nil end
      if info.appendix then return nil end
      chapter = info.chapter
    end
    span.classes:insert("ref-noprefix")
    link.content = pandoc.Inlines({
      pandoc.Str("第 "), span,
      pandoc.Str(chapter and " 章" or " 节"),
    })
    return link
  end
  local txt = pandoc.utils.stringify(link.content)
  local num = txt:match("章节[%s\u{a0}]*([%d%.]+)%s*$")
  if num then
    link.content = pandoc.Inlines({ pandoc.Str("第 " .. num .. " 章") })
    return link
  end
  num = txt:match("小节[%s\u{a0}]*([%d%.]+)%s*$")
  if num then
    link.content = pandoc.Inlines({ pandoc.Str("第 " .. num .. " 节") })
    return link
  end
  return nil
end

-- 3) 链接目标 #eq-* 且文本为 Quarto 的「式 N」形式 -> 「式（N）」；
--    [-@eq-x] 抑制前缀时文本只有编号 -> 只出「（N）」
local function Link(link)
  if IS_TYPST then return nil end
  local fixed = sec_link(link)
  if fixed ~= nil then return fixed end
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

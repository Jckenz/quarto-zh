-- zh-slides.lua —— zh-revealjs 章节过渡页底色
--
--   一级标题（`#`）产生的整页 section slide 用 reveal 的
--   `data-background-color` 铺满藏青底色，而不是在 CSS 里给 section
--   画背景（后者只盖住内容区、溢出文字露白边）。Quarto 会把标题上的
--   `background-color` 属性写成 section 的 data-background-color，
--   reveal 随后自动加 has-dark-background 类，文字配色由
--   zh-slides.scss 的 .has-dark-background 规则负责。
--
--   颜色与 zh-slides.scss 的 $primary 必须一致（scss 变量在 Lua 里读不到，
--   改主题色时两处一起改）。作者若自己写了 background-color/
--   background-image，不覆盖。
--
-- 由 _extension.yml 注册为 zh-revealjs 的 post-render 过滤器。

if not FORMAT:match("revealjs") then return {} end

local NAVY = "#1f3a68"   -- 与 zh-slides.scss 的 $primary 一致

local function Header(h)
  if h.level ~= 1 then return nil end
  if h.attributes["background-color"] or h.attributes["background-image"] then
    return nil
  end
  h.attributes["background-color"] = NAVY
  return h
end

return { { Header = Header } }

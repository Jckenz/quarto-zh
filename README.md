# quarto-zh —— Quarto 中文格式扩展（论文 / 讲义 / 书 / 幻灯片）

一套面向中文写作的 Quarto 格式扩展：`zh-docx`（Word）、`zh-typst`（Typst PDF）、
`zh-html`（网页）、`zh-revealjs`（幻灯片）。默认实现常见的中文排版要求：
宋体正文黑体标题、首行缩进 2 字符、三线表满版心、图表按章编号、
GB/T 7714—2025 参考文献、公式引用「式（1）」。

## 安装

需要 Quarto ≥ 1.4。两条命令各装一种模板（在项目目录外执行，会创建新项目目录）：

```bash
quarto use template Jckenz/quarto-zh/article   # 单篇文档（论文/讲义/报告）
quarto use template Jckenz/quarto-zh/book      # Quarto book 书稿
```

固定版本（推荐，避免上游更新带来的变化）：

```bash
quarto use template Jckenz/quarto-zh/article@v1.2.2
quarto use template Jckenz/quarto-zh/book@v1.2.2
```

备选：在 GitHub 仓库页面 Download ZIP，解压后把 `article/` 或 `book/`
整个目录当作项目目录使用（无需 quarto use，直接 `quarto render`）。

说明：`quarto use template` 只复制模板正文文件（`_quarto.yml`、
`_extensions/`、`index.qmd` 等），不会复制 `.gitignore`、`.vscode/` 等
点开头文件——不影响渲染，需要版本管理时在项目目录自行 `git init`。

## 渲染

```bash
quarto render                    # 按 _quarto.yml 全部渲染
quarto render --to zh-docx       # 只出 Word
quarto render --to zh-html       # 只出单文件 HTML
quarto render --to zh-typst      # 只出 PDF（Typst 引擎）
quarto preview                   # 实时预览
```

幻灯片：`slides.qmd`（article 模板自带）渲染出单文件 `_output/slides.html`，
拷走即可放映；要 PDF 用浏览器打开 `slides.html?print-pdf` 后 Ctrl+P
「另存为 PDF」（边距选「无」，勾选「背景图形」）；逐条动画需要逐步分页时，
在文档 YAML 加 `pdf-separate-fragments: true`。

书稿（book 模板）：`quarto render` 出在线书稿；
`quarto render --profile print` 加出 `_output/book-zh.pdf` 与 `.docx` 合并本；
`--to zh-docx` 只出 Word。章节在 `_quarto.yml` 的 `book.chapters` 登记，
附录用 `book.appendices:`，图表公式编号自动带章号（图 2.1、式（2.1）），
附录章用字母（A.1）。book 模板根目录的 `zh-language.yml` 与
`chinese-gb7714-2025-numeric.csl` 是 `_extensions/zh/` 内同名文件的副本；
升级 `zh` 扩展时，如需新版本请从扩展目录复制替换这两个文件。

## 覆盖默认值

格式默认值都在 `_extensions/zh/_extension.yml`；按
「扩展默认值 < `_quarto.yml` < 文档 YAML」的优先级覆盖。
例如项目级 `format: {zh-docx: {toc: true}}` 给所有 docx 开目录。

## 默认排版规则

| 项目 | 约定 |
|---|---|
| 正文 | 宋体小四（12pt），首行缩进 2 字符，1.5 倍行距 |
| 标题 | 黑体，一级三号/二级四号/三级及以下小四，纯黑 |
| 页面 | A4，四边距 2.5cm |
| 表格 | 三线表（顶/底线 1.5pt、表头线 1pt），满版心，表题五号居中 |
| 图 | 图题五号居中；book 中按章编号（图 2.1，附录 A.1） |
| 公式 | 编号右对齐；引用渲染为「式（1）」（book 中「式（2.1）」） |
| 参考文献 | GB/T 7714—2025（2015 版保留），悬挂缩进，顺序编码制为默认 |
| 脚注 | 小五（9pt） |
| 幻灯片 | 白底藏青学术主题；一级标题页为章节过渡页 |

## 换模板 / 换引用格式

- 参考文献样式：顶层 YAML 键 `zh-csl` 一键切换，对所有格式同时生效——
  `author-date`（著者-出版年）、`numeric-2015` / `author-date-2015`
  （仍要求 GB/T 7714—2015 的学校用，文件保留在扩展内）、
  或项目内 `.csl` 相对路径（如 `zh-csl: styles/my.csl`）。
- 英文排版：`format.zh-docx.reference-doc: _extensions/zh/reference-en.docx`；
  `format.zh-typst.template-partials: [_extensions/zh/typst-show.typ, _extensions/zh/typst-template-en.typ]`

## 已知问题

- Word 输出不要用手写 callout 块（`::: {.callout-note}`），需要强调用普通段落。
- Windows 上子目录里的文档渲染 zh-typst 会报
  `path must not contain a backslash`——该目录用 `_metadata.yml` 把
  `format:` 限定为 zh-docx/zh-html 绕开；`quarto render 中文文件名`
  也可能拼错路径，改在子目录里 `quarto render 文件名`，或裸 `quarto render`。
- 表格请用 pipe 表格并保留表头行——三线表样式只对表结构生效。

## 许可

代码与模板文件 MIT（见 LICENSE）；`_extensions/zh/` 内 4 个
GB/T 7714 CSL 文件来自 zotero-chinese 样式库（作者 Zeping Lee 等），
按 CC BY-SA 3.0 许可，署名信息保留在文件头部。

## 更新记录

- **v1.2.2**：book 模板不再引用 `_extensions/` 内路径——`language:`/`csl:`
  改指项目根目录的同名副本（由工具从扩展复制），`quarto use template`
  命令安装（扩展落在 `_extensions/<org>/zh`）后可直接渲染。
- **v1.2.1**：附录章标题改为「附录 A　标题」（原为英文 Appendix）。
- **v1.2.0**：扩展 1.2.0。章节引用写作「第 N 章」「第 N.1 节」；book 打印版每章另起页
  （GB/T 7713.1—2025 5.3.1）；附录标签改为「附录」（book 的 `_quarto.yml` 增加
  `language: _extensions/zh/zh-language.yml`）；book 脚手架补示例图。
- **v1.1.0**：扩展同步母版 1.1.0（Word 页码、并排子图、PDF 参考文献改用 citeproc 等）；
  扩展目录改为 `_extensions/zh/`（与随书说明一致）。
- **v1.0.1**：修复从 GitHub 安装后 PDF 渲染报 "file not found"
  （参考文献样式路径写死 `_extensions/zh`，未适配 `<org>` 子层）；
  新增顶层键 `zh-csl` 一键切换参考文献样式。
- **v1.0.0**：首次发布。

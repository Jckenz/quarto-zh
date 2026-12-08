// typst-template.typ —— 中文排版模板（zh-typst 格式）
//
// 中文排版规则见母版 README「中文排版规则」：正文宋体小四 12pt、
// 首行缩进 2 字符、1.5 倍行距；标题黑体黑色左对齐（三号/四号/小四）；
// 三线表（顶/底线 1.5pt、表头线 1pt）；图表题注五号居中；
// 参考文献五号；脚注小五。
//
// article() 由 typst-show.typ 调用，参数对应 Pandoc 元数据；
// 参数表须与 typst-show.typ 可能传入的键保持兼容（heading-* 系列
// brand 参数会被传入但按中文排版固定值处理）。

#let article(
  title: none,
  subtitle: none,
  authors: none,
  date: none,
  abstract: none,
  abstract-title: none,
  cols: 1,
  margin: (x: 2.5cm, y: 2.5cm),
  paper: "a4",
  lang: "zh",
  region: "CN",
  font: ("Times New Roman", "SimSun"),
  fontsize: 12pt,                 // 小四
  title-size: 22pt,               // 二号
  subtitle-size: 14pt,            // 四号
  h1-size: 16pt,                  // 三号
  h2-size: 14pt,                  // 四号
  h3-size: 12pt,                  // 小四
  caption-size: 10.5pt,           // 五号
  table-size: 10.5pt,             // 五号
  bib-size: 10.5pt,               // 五号
  footnote-size: 9pt,             // 小五
  body-leading: 1.27em,           // 正文行距：12pt 时基线间距 ≈23.4pt，与 Word 1.5 倍一致
  dense-leading: 0.58em,          // 题注/表格/文献行距：10.5pt 时基线间距 ≈13.3pt，与 Word 单倍一致
  heading-family: ("Times New Roman", "SimHei"),
  heading-weight: "bold",         // 以下为 brand 兼容参数，模板内固定处理
  heading-style: "normal",
  heading-color: black,
  heading-decoration: none,
  heading-background-color: none,
  heading-line-height: 0.65em,
  sectionnumbering: none,
  chapter-numbering: false,
  toc: false,
  toc_title: none,
  toc_depth: none,
  toc_indent: 1.5em,
  doc,
) = {
  set page(
    paper: paper,
    margin: margin,
    // 页脚页码：五号居中（与 Word 版一致）
    footer: align(center, text(size: 10.5pt, context counter(page).display("1"))),
  )
  set text(lang: lang,
           region: region,
           font: font,
           size: fontsize)
  set par(justify: true,
          leading: body-leading,
          spacing: body-leading,
          first-line-indent: (amount: 2em, all: true))
  // heading 编号：正常章用 sectionnumbering（"1.1.a"）；附录章（appendix-state
  // 已开启）用字母。两种触发：Quarto 发 `#show: appendices.with`（book 含
  // part 时），或不编号的 [Appendices]/[附录] 分隔标题（无 part 时，见下面
  // 的 show heading 规则）。
  set heading(numbering: (..nums) => {
    if state("appendix-state", none).get() != none {
      numbering("A.1", ..nums.pos())
    } else if sectionnumbering != none {
      numbering(sectionnumbering, ..nums.pos())
    } else {
      none
    }
  })
  // 无 part 的 book：Quarto 只发不编号的「Appendices/附录」分隔标题 +
  // <appendices> 标签，附录章仍是普通编号标题——这里把它当作进入附录的
  // 开关：清零 heading 计数器（下一章即从 A 起）并开启 appendix-state。
  show heading.where(level: 1): it => {
    if (it.numbering == none
        and (it.body == [Appendices] or it.body == [Appendix] or it.body == [附录])) {
      counter(heading).update(0)
      state("appendix-state", none).update([附录])
      it
    } else {
      it
    }
  }

  // 中文题注分隔符：「图 1」与图题之间空一个汉字符宽度（U+3000），
  // 与 docx/html 的 crossref.title-delim: "　" 一致
  set figure.caption(separator: [　])
  // book（crossref.chapters 自动开启）时图表编号带章号，与 Quarto 注入的
  // 每章计数器清零、subfloat-numbering 的 "1.1a" 保持一致；单篇文档仍是 "1"
  set figure(numbering: n => {
    let chapter = if chapter-numbering { counter(heading).get().first() } else { 0 }
    if chapter > 0 {
      let pattern = if state("appendix-state", none).get() != none { "A.1" } else { "1.1" }
      numbering(pattern, chapter, n)
    } else {
      numbering("1", n)
    }
  })

  // 书籍模式（chapter-numbering，即 crossref.chapters）下公式编号与
  // docx 一致：每章重新编号并带章号 "(2.1)"，附录章用 "(A.1)"。
  // Quarto 对每个公式显式传 numbering: equation-numbering，set/show 规则
  // 都无法覆盖（show 里重建 math.equation 会无限递归）；解法是模板文件尾部
  // 在文件作用域重新绑定 equation-numbering（遮蔽 Quarto 的 "(1)"），
  // 按此状态判断是否启用章号——article 的参数在文件作用域不可见，故用
  // state 传递。每章清零由 Quarto 注入的 heading 钩子完成。
  state("zh-eq-chapter", false).update(chapter-numbering)

  // 节标题：黑体加粗、纯黑、左对齐；一级三号、二级四号、三级及以下小四
  show heading: it => {
    let sz = if it.level == 1 { h1-size } else if it.level == 2 { h2-size } else { h3-size }
    block(above: 1em, below: 0.6em)[
      #set text(font: heading-family, weight: "bold", fill: black, size: sz)
      #set par(first-line-indent: 0em, leading: dense-leading)
      #it
    ]
  }

  // 三线表：无内部线；顶/底线 1.5pt（block 边线），表头线 1pt（Quarto
  // 在表头行下发 table.hline()）。单元格五号、单倍行距、无首行缩进
  set table(stroke: none, inset: (x: 5pt, y: 5pt))
  set table.hline(stroke: 1pt)
  show table: it => {
    set text(size: table-size)
    set par(first-line-indent: 0em, leading: dense-leading, spacing: dense-leading)
    block(stroke: (top: 1.5pt, bottom: 1.5pt), it)
  }

  // 图表题注：五号宋体居中，无首行缩进
  show figure.caption: it => {
    set text(size: caption-size, font: ("Times New Roman", "SimSun"))
    set par(first-line-indent: 0em, leading: dense-leading)
    align(center, it)
  }

  // 浮动体、列表、代码块内不做首行缩进
  show figure: set par(first-line-indent: 0em)
  show list: set par(first-line-indent: 0em)
  show enum: set par(first-line-indent: 0em)
  show raw.where(block: true): set par(first-line-indent: 0em, leading: dense-leading)

  // 脚注小五
  show footnote.entry: it => {
    set text(size: footnote-size)
    set par(first-line-indent: 0em, leading: dense-leading)
    it
  }

  // 参考文献五号、单倍行距、悬挂缩进。
  // zh-typst 走 citeproc：pandoc 把条目排在 <refs> 标签的 block 里，
  // 标题由 reference-section-title（单篇）或 references.qmd 的一级
  // 「参考文献」章标题（book）提供，不会重复。
  // 下方 typst bibliography 的两条规则只在 citeproc 关闭时才有对象。
  set bibliography(title: none) if chapter-numbering
  show bibliography: it => {
    set text(size: bib-size)
    set par(first-line-indent: 0em, leading: dense-leading)
    it
  }
  show <refs>: it => {
    set text(size: bib-size)
    set par(first-line-indent: 0em, leading: dense-leading,
            spacing: dense-leading, hanging-indent: 2em)
    it
  }

  // 公式交叉引用：Quarto 发出 #ref(<eq-x>, supplement: [式])，这里改排为
  // 全角括号「式（1）」，与 docx/html 的 zh-caption.lua 一致；编号取公式
  // 对象自身计数（book 中带章号则显示为 式（2.1））。
  // supplement: none（Quarto 的 [-@eq-x] 抑制前缀写法）→ 只出「（1）」；
  // auto → 默认前缀「式」。其他引用不变。
  // 章节/小节/附录引用：Quarto 发出 #ref(<sec-x>, supplement: [章节/小节/附录])，
  // 分别改排为「第 3 章」「第 1.1 节」「附录 A」（与 zh-caption.lua 一致）。
  // 抑制前缀 [-@sec-x]（supplement: none）→ 只出编号。编号取 heading 计数器，
  // book 中章号即一级标题编号；附录章按字母。
  show ref: it => {
    let el = it.element
    if el == none { return it }
    if el.func() == heading {
      let hnums = counter(heading).at(el.location())
      let is-apx = state("appendix-state", none).at(el.location()) != none
      let supp = it.supplement
      let num
      if is-apx {
        num = numbering("A.1", ..hnums)
      } else if hnums.len() == 1 {
        num = numbering("1", ..hnums)
      } else {
        num = numbering("1.1", ..hnums)
      }
      if supp == none {
        return link(el.location(), [#num])
      }
      let s = [#supp]
      if s == [章节] {
        return link(el.location(), [第 #hnums.first() 章])
      } else if s == [小节] {
        return link(el.location(), [第 #num 节])
      } else {
        return link(el.location(), [#supp #num])
      }
    }
    if el.func() != math.equation { return it }
    // 编号与公式对象显示的一致：书籍模式下带章号（"2.1"/"A.1"）
    let eqn = counter(math.equation).at(el.location())
    let num = if chapter-numbering {
      let chapter = counter(heading).at(el.location()).first()
      let pattern = if state("appendix-state", none).at(el.location()) != none { "A.1" } else { "1.1" }
      numbering(pattern, chapter, ..eqn)
    } else {
      numbering("1", ..eqn)
    }
    if it.supplement == none {
      link(el.location(), [（#num）])
    } else {
      let supp = if it.supplement == auto { [式] } else { it.supplement }
      link(el.location(), [#supp（#num）])
    }
  }

  // 文档标题：黑体二号居中；副标题四号；作者/日期居中用正文字体
  if title != none {
    align(center)[#block(inset: (top: 0.5em, bottom: 1.5em))[
      #set par(first-line-indent: 0em, leading: dense-leading)
      #text(font: heading-family, weight: "bold", size: title-size)[#title]
      #if subtitle != none {
        parbreak()
        text(font: heading-family, weight: "bold", size: subtitle-size)[#subtitle]
      }
    ]]
  }

  if authors != none {
    let count = authors.len()
    let ncols = calc.min(count, 3)
    set par(first-line-indent: 0em)
    grid(
      columns: (1fr,) * ncols,
      row-gutter: 1.5em,
      column-gutter: 2em,
      ..authors.map(author =>
          align(center)[
            #author.name \
            #author.affiliation \
            #author.email
          ]
      )
    )
  }

  if date != none {
    align(center)[#block(inset: 1em)[
      #set par(first-line-indent: 0em)
      #date
    ]]
  }

  // 摘要：「摘要」二字黑体加粗，正文宋体，无首行缩进
  if abstract != none {
    block(inset: (x: 2em, y: 1em))[
      #set par(first-line-indent: 0em)
      #text(font: heading-family, weight: "bold")[#abstract-title]#h(1em)#abstract
    ]
  }

  if toc {
    block(above: 0em, below: 2em)[
    #outline(
      title: toc_title,
      depth: toc_depth,
      indent: toc_indent
    );
    ]
  }

  if cols == 1 {
    doc
  } else {
    columns(cols, doc)
  }
}

// ---- Quarto book 结构钩子 --------------------------------------------------
// book 项目（type: book）的 typst 输出会调用 #part[部名]（book.parts）与
// #show: appendices.with("附录", hide-parent: true)（book.appendices 之前），
// 这两个函数必须由模板提供，否则编译报 unknown variable。

// 分部页：另起一页，黑体二号居中
#let part(title) = {
  pagebreak(weak: true)
  align(center + horizon)[
    #text(font: ("Times New Roman", "SimHei"), weight: "bold", size: 22pt)[#title]
  ]
  pagebreak(weak: true)
}

// 附录：章序号改用字母（A、B、…），图表/公式编号前缀变 "A.1"——
// 由 appendix-state 状态驱动（Quarto 注入的编号函数与本模板的
// figure/公式编号都读它）；heading 计数器清零使第一章为 A。
#let appendices(title, doc, hide-parent: false) = {
  counter(heading).update(0)
  state("appendix-state", none).update(title)
  set heading(numbering: (..nums) => numbering("A.1", ..nums.pos()))
  doc
}

// 遮蔽 Quarto 在本模板之前 emit 的 `#let equation-numbering = "(1)"`：
// 生成的 .typ 中本模板文本先于正文求值，后绑定的同名 let 覆盖先绑定的，
// 正文里每个公式的 `numbering: equation-numbering` 因而得到下面的函数。
// 书籍模式（zh-eq-chapter，由 article 依 chapter-numbering 设置）→ 章号
// "(2.1)"，附录章 "(A.1)"（章节计数器已由 appendices 清零并重编为字母）；
// 其他情况保持 Quarto 原样 "(1)"。
#let equation-numbering = n => {
  if state("zh-eq-chapter", false).get() {
    let chapter = counter(heading).get().first()
    if chapter > 0 {
      let pattern = if state("appendix-state", none).get() != none { "A.1" } else { "1.1" }
      numbering("(" + pattern + ")", chapter, n)
    } else {
      numbering("(1)", n)
    }
  } else {
    numbering("(1)", n)
  }
}

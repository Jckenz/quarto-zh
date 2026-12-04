// typst-template-en.typ —— English typst template for the zh format family.
//
// Companion to typst-template.typ (same article() signature, called from
// typst-show.typ): same three-line tables, heading sizes and chapter-aware
// figure numbering, but Times-only fonts, 11pt body, no first-line indent
// and no Chinese caption/ref rules.

#let article(
  title: none,
  subtitle: none,
  authors: none,
  date: none,
  abstract: none,
  abstract-title: none,
  cols: 1,
  margin: (x: 1.25in, y: 1.25in),
  paper: "us-letter",
  lang: "en",
  region: "US",
  font: ("Times New Roman",),
  fontsize: 11pt,
  title-size: 22pt,
  subtitle-size: 14pt,
  h1-size: 16pt,
  h2-size: 14pt,
  h3-size: 12pt,
  caption-size: 10.5pt,
  table-size: 10.5pt,
  bib-size: 10.5pt,
  footnote-size: 9pt,
  body-leading: 0.65em,
  dense-leading: 0.65em,
  heading-family: ("Times New Roman",),
  heading-weight: "bold",        // brand-compat params, fixed handling below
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
    numbering: "1",
  )
  set text(lang: lang,
           region: region,
           font: font,
           size: fontsize)
  set par(justify: true,
          leading: body-leading,
          spacing: body-leading)
  // Heading numbering: sectionnumbering for normal chapters; letters once
  // appendix-state is on. Two triggers: Quarto's `#show: appendices.with`
  // (book with parts), or an unnumbered [Appendices]/[附录] divider heading
  // (book without parts — see the show rule below).
  set heading(numbering: (..nums) => {
    if state("appendix-state", none).get() != none {
      numbering("A.1", ..nums.pos())
    } else if sectionnumbering != none {
      numbering(sectionnumbering, ..nums.pos())
    } else {
      none
    }
  })
  // Book without parts: Quarto emits only an unnumbered "Appendices"/"附录"
  // divider heading + <appendices> label; appendix chapters stay ordinary
  // numbered headings. Treat the divider as the switch: reset the heading
  // counter (next chapter = A) and turn on appendix-state.
  show heading.where(level: 1): it => {
    if (it.numbering == none
        and (it.body == [Appendices] or it.body == [Appendix] or it.body == [附录])) {
      counter(heading).update(0)
      state("appendix-state", none).update([Appendix])
      it
    } else {
      it
    }
  }

  // Chapter-aware figure numbering (book projects): "1.1" inside chapters,
  // plain "1" otherwise; appendix pattern "A.1" matches Quarto's injected state.
  set figure(numbering: n => {
    let chapter = if chapter-numbering { counter(heading).get().first() } else { 0 }
    if chapter > 0 {
      let pattern = if state("appendix-state", none).get() != none { "A.1" } else { "1.1" }
      numbering(pattern, chapter, n)
    } else {
      numbering("1", n)
    }
  })

  // Book mode (chapter-numbering = crossref.chapters): equation numbers carry
  // the chapter prefix "(2.1)", "(A.1)" in appendices; the per-chapter counter
  // reset is injected by Quarto itself. Quarto passes `numbering:
  // equation-numbering` explicitly per equation, which set/show rules cannot
  // override (rebuilding math.equation in a show rule recurses); the template
  // instead rebinds `equation-numbering` at file scope (end of this file) and
  // uses this state — article params are not visible at file scope.
  state("zh-eq-chapter", false).update(chapter-numbering)

  // Headings: bold, black, left aligned; h1 16pt / h2 14pt / h3+ 12pt
  show heading: it => {
    let sz = if it.level == 1 { h1-size } else if it.level == 2 { h2-size } else { h3-size }
    block(above: 1em, below: 0.6em)[
      #set text(font: heading-family, weight: "bold", fill: black, size: sz)
      #set par(leading: dense-leading)
      #it
    ]
  }

  // Three-line tables: no inner rules; top/bottom rules 1.5pt via block
  // border, header rule 1pt via Quarto's table.hline(). Cells at table-size.
  set table(stroke: none, inset: (x: 5pt, y: 5pt))
  set table.hline(stroke: 1pt)
  show table: it => {
    set text(size: table-size)
    set par(leading: dense-leading, spacing: dense-leading)
    block(stroke: (top: 1.5pt, bottom: 1.5pt), it)
  }

  show figure.caption: it => {
    set text(size: caption-size)
    set par(leading: dense-leading)
    align(center, it)
  }

  show footnote.entry: it => {
    set text(size: footnote-size)
    set par(leading: dense-leading)
    it
  }

  // In books the references chapter's own heading is the title — typst's
  // auto bibliography title would duplicate it; single docs keep it.
  set bibliography(title: none) if chapter-numbering
  show bibliography: it => {
    set text(size: bib-size)
    set par(leading: dense-leading)
    it
  }

  if title != none {
    align(center)[#block(inset: (top: 0.5em, bottom: 1.5em))[
      #set par(leading: dense-leading)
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
      #date
    ]]
  }

  if abstract != none {
    block(inset: (x: 2em, y: 1em))[
      #text(font: heading-family, weight: "bold")[#abstract-title] #h(1em) #abstract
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

// ---- Quarto book structure hooks ------------------------------------------
// Quarto book typst output calls #part[title] (book.parts) and
// #show: appendices.with(..., hide-parent: true) before book.appendices;
// the template must provide both or compilation fails.

// Part divider: own page, bold centred title
#let part(title) = {
  pagebreak(weak: true)
  align(center + horizon)[
    #text(font: ("Times New Roman",), weight: "bold", size: 22pt)[#title]
  ]
  pagebreak(weak: true)
}

// Appendices: lettered chapter numbers (A, B, ...), figure/equation
// numbering "A.1" driven by the shared appendix-state.
#let appendices(title, doc, hide-parent: false) = {
  counter(heading).update(0)
  state("appendix-state", none).update(title)
  set heading(numbering: (..nums) => numbering("A.1", ..nums.pos()))
  doc
}

// Shadow Quarto's `#let equation-numbering = "(1)"` emitted before this
// template: later file-scope bindings win, so per-equation
// `numbering: equation-numbering` resolves to the function below.
// Book mode (zh-eq-chapter, set by article from chapter-numbering) gives
// "(2.1)" per chapter and "(A.1)" in appendices; otherwise Quarto's "(1)".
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

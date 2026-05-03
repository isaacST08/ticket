// **=======================================**
// ||          <<<<< OPTIONS >>>>>          ||
// **=======================================**

#let ticket_type_max_font_size = 3.15em
#let ticket_type_min_font_size = 2.05em

#let title_max_font_size = 2.08em
#let title_min_font_size = 1.69em

#let sub_title_max_font_size = 1.62em
#let sub_title_min_font_size = 1.31em


// **========================================**
// ||          <<<<< CLI ARGS >>>>>          ||
// **========================================**

#let ticket_type = sys.inputs.at("ticket_type", default: "Ticket")
#let title = sys.inputs.at("title", default: none)
#let sub_title = sys.inputs.at("sub_title", default: none)
#let due_date_str = sys.inputs.at("due_date_str", default: none)
#let due_time_str = sys.inputs.at("due_time_str", default: none)
#let extra_content = sys.inputs.at("extra_content", default: none)
#let ticket_revision = int(sys.inputs.at("revision", default: 1))
#let uid_binary_code = sys.inputs.at("uid_binary_code", default: none)
#let uid_bit_size = (
  float(sys.inputs.at("uid_bit_size", default: 4800)) * 0.001pt
)
#let ticket_width = sys.inputs.at("width", default: 576)
#(
  ticket_width = (if type(ticket_width) == int { ticket_width } else { 576 })
    * 1pt
)


// **=======================================**
// ||          <<<<< WRAP-IT >>>>>          ||
// **=======================================**

/*
 * The following code, until stated otherwise, is a copy of the "wrap-it" typst
 * package and sourced from https://github.com/ntjess/wrap-it.
 *
 * It is included here to restrict this typst document to a single file as to be
 * included as an embedded file inside the "ticket" binary.
 */

#let styled = text(red)[lorem].func()

#let _gridded(dir, fixed, to-wrap, ..kwargs) = {
  let dir-kwargs = (:)
  if dir not in (ltr, rtl) {
    panic("Specify either `rtl` or `ltr` as the wrap direction")
  }
  let args = if dir == rtl {
    (to-wrap, fixed)
  } else {
    (fixed, to-wrap)
  }
  grid(..args, columns: 2, rows: 2, column-gutter: 1em, ..kwargs)
}

#let _grid-height(content, container-size) = {
  measure(box(width: container-size.width, content)).height
}

#let _get-chunk(words, end, reverse, start: 0) = {
  if end < 0 {
    return words.join(" ")
  }
  if reverse {
    words = words.rev()
  }
  let subset = words.slice(start, end)
  if reverse {
    subset = subset.rev()
  }
  subset.join(" ")
}

#let _get-wrap-index(height-func, words, goal-height, reverse) = {
  for index in range(1, words.len(), step: 1) {
    let cur-height = height-func(_get-chunk(words, index, reverse))
    if cur-height > goal-height {
      return index - 1
    }
  }
  return -1
}

#let _rewrap(element, new-content) = {
  let fields = element.fields()
  for key in ("body", "text", "children", "child") {
    if key in fields {
      let _ = fields.remove(key)
    }
  }
  let positional = (new-content,)
  if "styles" in fields {
    positional.push(fields.remove("styles"))
  }
  element.func()(..fields, ..positional)
}

#let split-other(body, height-func, goal-height, align, splitter-func) = {
  (wrapped: none, rest: body)
}

#let split-has-text(body, height-func, goal-height, align, splitter-func) = {
  let words = body.text.split(" ")
  let reverse = align.y == bottom
  let wrap-index = _get-wrap-index(height-func, words, goal-height, reverse)
  let _rewrap = _rewrap.with(body)
  if wrap-index > 0 {
    let chunk = _rewrap(_get-chunk(words, wrap-index, reverse))
    let end-chunk = _rewrap(_get-chunk(
      words,
      words.len(),
      reverse,
      start: wrap-index,
    ))
    (
      wrapped: context {
        chunk
        linebreak(justify: par.justify)
      },
      rest: end-chunk,
    )
  } else {
    (wrapped: none, rest: body)
  }
}

#let split-has-children(
  body,
  height-func,
  goal-height,
  align,
  splitter-func,
) = {
  let reverse = align.y == bottom
  let children = if reverse {
    body.children.rev()
  } else {
    body.children
  }
  for (ii, child) in children.enumerate() {
    let prev-children = children.slice(0, ii).join()
    let new-height-func(child) = {
      height-func((prev-children, child).join())
    }
    let height = new-height-func(child)
    if height <= goal-height {
      continue
    }
    // height func calculator should now account for prior children
    let split = splitter-func(child, new-height-func, goal-height, align)
    let new-children = (..children.slice(0, ii), split.wrapped)
    let new-rest = children.slice(ii + 1)
    if split.rest != none {
      new-rest.insert(0, split.rest)
    }
    if reverse {
      new-children = new-children.rev()
      new-rest = new-rest.rev()
    }
    return (
      wrapped: _rewrap(body, new-children),
      rest: _rewrap(body, new-rest),
    )
  }
  panic("This function should only be called if the seq child should be split")
}

#let split-has-body(body, height-func, goal-height, align, splitter-func) = {
  // Elements that can be split and have a 'body' field.
  let splittable = (
    strong,
    emph,
    underline,
    stroke,
    overline,
    highlight,
    list.item,
    styled,
  )

  let new-height-func(content) = {
    height-func(_rewrap(body, content))
  }
  let args = (new-height-func, goal-height, align, splitter-func)
  let body-text = body.at("body", default: body.at("child", default: none))
  if body.func() in splittable {
    let result = splitter-func(body-text, new-height-func, goal-height, align)
    if result.wrapped != none {
      return (
        wrapped: _rewrap(body, result.wrapped),
        rest: _rewrap(body, result.rest),
      )
    } else {
      return split-other(body, ..args)
    }
  }
  // Shape doesn't split nicely, so treat it as unwrappable
  return split-other(body, ..args)
}

#let splitter(body, height-func, goal-height, align) = {
  let self-height = height-func(body)
  if self-height <= goal-height {
    return (wrapped: body, rest: none)
  }
  if type(body) == str {
    body = text(body)
  }
  let body-splitter = if body.has("text") {
    split-has-text
  } else if body.has("body") or body.has("child") {
    split-has-body
  } else if body.has("children") {
    split-has-children
  } else {
    split-other
  }
  return body-splitter(body, height-func, goal-height, align, splitter)
}

#let _inner-wrap-content(
  to-wrap,
  y-align,
  grid-func,
  container-size,
  ..grid-kwargs,
) = {
  let height-func(txt) = _grid-height(grid-func(txt), container-size)
  let goal-height = height-func([])
  if y-align == top {
    goal-height += measure(v(1em)).height
  }
  let result = splitter(to-wrap, height-func, goal-height, y-align)
  if y-align == top {
    grid-func(result.wrapped)
    result.rest
  } else {
    result.rest
    grid-func(result.wrapped)
  }
}

/// Places `to-wrap` next to `fixed`, wrapping `to-wrap` as its height overflows `fixed`.
///
/// *Basic Use:*
/// ```typ
/// #let body = lorem(40)
/// #wrap-content(rect(fill: teal), body)
/// ```
///
/// *Something More Fun:*
/// ```typ
/// #set par(justify: true)
/// // Helpers; not required
/// #let grad(map) = {
///   gradient.linear(
///     ..eval("color.map." + map)
///   )
/// }
/// #let make-fig(fill) = {
///   set figure.caption(separator: "")
///   fill = grad(fill)
///   figure(
///     rect(fill: fill, radius: 0.5em),
///     caption: [],
///   )
/// }
/// #let (fig1, fig2) = {
///   ("viridis", "plasma").map(make-fig)
/// }
/// #wrap-content(fig1, body, align: right)
/// #wrap-content(fig2, [#body #body], align: bottom)
/// ```
///
/// Note that you can increase the distance between a figure's bottom and the wrapped
/// text by boxing it with an inset:
/// ```typ
/// #let spaced = box(
///   make-fig("rocket"),
///   inset: (bottom: 0.3em)
/// )
/// #wrap-content(spaced, body)
/// ```
///
/// - fixed (content): Content that will not be wrapped, (i.e., a figure).
///
/// - to-wrap (content): Content that will be wrapped, (i.e., text). Currently, logic
///   works best with pure-text content, but hypothetically will work with any `content`.
///
/// - align (alignment): Alignment of `fixed` relative to `to-wrap`. `top` will align
///   the top of `fixed` with the top of `to-wrap`, and `bottom` will align the bottom of
///   `fixed` with the bottom of `to-wrap`. `left` and `right` alignments determine
///   horizontal alignment of `fixed` relative to `to-wrap`. Alignments can be combined,
///   i.e., `bottom + right` will align the bottom-right corner of `fixed` with the
///   bottom-right corner of `to-wrap`.
///  ```typ
///  #wrap-content(
///    make-fig("turbo"),
///    body,
///    align: bottom + right
///  )
///  ```
///
/// - size (size, auto): Size of the wrapping container. If `auto`, this will be set to
///   the current container size. Otherwise, wrapping logic will attempt to stay within
///   the provided constraints.
///
/// - ..grid-kwargs (any): Keyword arguments to pass to the underlying `grid` function.
///   Of note:
///     - `column-gutter` controls horizontal margin between `fixed` and `to-wrap`. Or,
///       you can surround the fixed content in a box with `(inset: ...)` for more
///       fine-grained control.
///     - `columns` can be set to force sizing of `fixed` and `to-wrap`. For instance,
///       `columns: (50%, 50%)` will force `fixed` and `to-wrap` to each take up half
///       of the available space. If content isn't this big, the fill will be blank
///       margin.
///  ```typ
///  #let spaced = box(
///    make-fig("mako"), inset: 0.5em
///  )
///  #wrap-content(spaced, body)
///  ```
///  ```typ
///  #wrap-content(
///    make-fig("spectral"),
///    body,
///    align: bottom,
///    columns: (50%, 50%),
///  )
///  ```
///
#let wrap-content(
  fixed,
  to-wrap,
  align: top + left,
  size: auto,
  ..grid-kwargs,
) = {
  if center in (align.x, align.y) {
    panic("Center alignment is not supported")
  }

  // "none" x alignment defaults to left
  let dir = if align.x == right {
    rtl
  } else {
    ltr
  }
  let gridded(..args) = box(_gridded(dir, fixed, ..grid-kwargs, ..args))
  // "none" y alignment defaults to top
  let y-align = if align.y == bottom {
    bottom
  } else {
    top
  }

  if size != auto {
    _inner-wrap-content(to-wrap, y-align, gridded, size, ..grid-kwargs)
  } else {
    layout(container-size => {
      _inner-wrap-content(
        to-wrap,
        y-align,
        gridded,
        container-size,
        ..grid-kwargs,
      )
    })
  }
}

/// Wrap a body of text around two pieces of content. The logic only works if enough text
/// exists to overflow both the top and bottom content. Use this instead of 2 separate
/// `wrap-content` calls if you want to avoid a paragraph break between the top and bottom
/// content.
///
/// *Example:*
/// ```typ
/// #let fig1 = make-fig("inferno")
/// #let fig2 = make-fig("rainbow")
/// #wrap-top-bottom(fig1, fig2, lorem(60))
/// ```
/// - top-fixed (content): Content that will not be wrapped, (i.e., a figure).
/// - bottom-fixed (content): Content that will not be wrapped, (i.e., a figure).
/// - body (content): Content that will be wrapped, (i.e., text)
/// - top-kwargs (any): Keyword arguments to pass to the underlying `wrap-content` function
///   for the top content. `x` alignment is kept (left/right), but `y` alignment is
///   overridden to `top`.
/// - bottom-kwargs (any): Keyword arguments to pass to the underlying `wrap-content` function
///   for the bottom content. `x` alignment is kept (left/right), but `y` alignment is
///   overridden to `bottom`.
///
#let wrap-top-bottom(
  top-fixed,
  bottom-fixed,
  body,
  top-kwargs: (:),
  bottom-kwargs: (:),
) = {
  top-kwargs = (
    top-kwargs
      + (
        align: top-kwargs.at("align", default: top + left).x + top,
      )
  )
  bottom-kwargs = (
    bottom-kwargs
      + (
        align: bottom-kwargs.at("align", default: bottom + right).x + bottom,
      )
  )
  layout(size => {
    let wrapfig(..args) = wrap-content(size: size, ..args)
    wrapfig(top-fixed, ..top-kwargs)[
      #wrapfig(bottom-fixed, ..bottom-kwargs)[
        #body
      ]
    ]
  })
}

/* ----- END OF WRAP-IT CODE ----- */


// **==========================================**
// ||          <<<<< PAGE SETUP >>>>>          ||
// **==========================================**

#set page(width: ticket_width, height: auto, margin: (y: 0.5pt, x: 0.3pt))
#set text(size: 32pt)

#set rect(radius: 13pt, stroke: (thickness: 7pt))



// **=========================================**
// ||          <<<<< FUNCTIONS >>>>>          ||
// **=========================================**

/// - date-str (str): ISO formatted date string.
/// - time-str (str): ISO formatted time string in 24 hour format.
#let parseDatetime(date-str, time-str) = {
  // Set up a dictionary for holding the parameters for the date-time.
  let dt_params = (:)

  // Parse values from the date and time strings.
  let (year, month, day) = if (type(date-str) == str) {
    date-str.split("-").map(e => int(e))
  } else { (none,) * 3 }
  let (hour, minute, second, ..) = (
    (
      if (type(time-str) == str) {
        time-str.split(":").map(e => int(e))
      } else { () }
    )
      + (none,) * 3
  )

  let noneFallback(val, default) = if (val != none) { val } else { default }

  // Construct the date-time with default values.
  let dt = datetime(
    year: noneFallback(year, 1970),
    month: noneFallback(month, 1),
    day: noneFallback(day, 1),
    hour: noneFallback(hour, 0),
    minute: noneFallback(minute, 0),
    second: noneFallback(second, 0),
  )

  return dt
}

#let elementFontScaler(min_font_size, max_font_size, elem_func) = {
  return (
    context [
      // Decrease the font size until it fits (or reaches the minimum font
      // size).
      #layout(size => {
        let _font_size = max_font_size

        // let ticket_type_element = ticket_type_element_constructor(font_size)
        let elem = elem_func(_font_size)
        while (
          _font_size >= min_font_size and measure(elem).width > size.width
        ) {
          _font_size = _font_size - 0.001em
          elem = elem_func(_font_size)
        }

        [#elem]
      })
    ]
  )
}

#let displayBinaryCode(binary_code, bit_size) = {
  return grid(
    columns: binary_code.first(default: (true,)).len(),
    gutter: 0pt,
    inset: 0pt,

    ..binary_code
      .flatten()
      .map(e => square(
        size: bit_size,
        stroke: none,
        fill: if e { black } else { white },
      ))
  )
}

#let ticketTemplate(
  ticket_type,
  title: none,
  sub_title: none,
  due_date_str: none,
  due_time_str: none,
  ticket_revision: 0,
  uid_binary_code: none,
  uid_bit_size: 4.0pt,
  content: none,
) = {
  let due_dt = parseDatetime(due_date_str, due_time_str)

  let due_grid_params = ()

  if (due_date_str != none) {
    due_grid_params.push(text([Due Date:]))
    due_grid_params.push(text(
      due_dt.display("[month repr:short] [day], [year]"),
      weight: 700,
      size: 1.4em,
    ))
  }
  if (due_time_str != none) {
    due_grid_params.push([Due Time:])
    due_grid_params.push(text(
      due_dt.display("[hour repr:24 padding:zero]:[minute padding:zero]"),
      weight: 700,
      size: 1.4em,
    ))
  }

  return context [
    #v(rect.stroke.thickness / 2.0)
    #align(center, rect(
      width: 100% - rect.stroke.thickness,
      inset: (top: 23pt, bottom: 19pt, rest: 2.5%),
      [
        #set align(center)

        #stack(
          dir: ttb,

          // ----- TICKET TYPE -----
          elementFontScaler(
            ticket_type_min_font_size,
            ticket_type_max_font_size,
            font_size => box(
              inset: (x: 6pt),
              rect(
                text(size: font_size, weight: 900, upper(eval(
                  ticket_type.trim(),
                  mode: "markup",
                ))),
                inset: 20pt,
              ),
            ),
          ),

          // ----- TITLE -----
          v(30pt),
          elementFontScaler(
            title_min_font_size,
            title_max_font_size,
            font_size => text(
              underline(
                smallcaps(if title != none {
                  eval(title, mode: "markup")
                } else { title }),
                stroke: (
                  cap: "round",
                ),
              ),
              size: font_size,
              weight: 600,
            ),
          ),

          // ----- SUB-TITLE -----
          v(26pt),
          elementFontScaler(
            sub_title_min_font_size,
            sub_title_max_font_size,
            font_size => text(
              smallcaps(if sub_title != none {
                eval(sub_title, mode: "markup")
              } else { sub_title }),
              size: font_size,
              weight: 600,
              style: "italic",
            ),
          ),

          // ----- DUE DATE -----
          ..if (due_date_str != none or due_time_str != none) {
            (
              v(31pt),
              line(length: 20%, stroke: (cap: "round", thickness: 3pt)),
              box(
                inset: (top: 26pt, bottom: 12pt),
                {
                  show grid: set text(size: 1.06em)
                  grid(
                    columns: 2,
                    align: (right + horizon, left + horizon),
                    column-gutter: 0.4em,
                    row-gutter: 0.5em,

                    ..due_grid_params
                  )
                },
              ),
            )
          },

          // Render any extra content.
          if (content != none or uid_binary_code != none) [
            #v(15pt)
            #line(length: 98%, stroke: (cap: "round", thickness: 2.4pt))
            #v(-0.55em)

            #let b_code = if (uid_binary_code != none) {
              align(bottom + right, displayBinaryCode(
                uid_binary_code,
                uid_bit_size,
              ))
            }

            #wrap-content(
              b_code,
              align(left, if type(content) == str {
                eval(content, mode: "markup")
              } else { content }),
              align: bottom + right,
              column-gutter: 1em,
            )
          ],
        )

      ],
    ))

    #v(rect.stroke.thickness / 2.0)

    #if (ticket_revision > 1) {
      let rev_angle = 30deg
      place(
        top + right,
        dx: rect.stroke.thickness * 0.5 * calc.cos(rev_angle),
        dy: -rect.stroke.thickness * 0.5 * calc.sin(rev_angle),
        rotate(
          30deg,
          reflow: true,
          rect(
            fill: black.transparentize(44%),
            radius: 5pt,
            stroke: white + rect.stroke.thickness * 0.5,
            text(
              size: 1.6em,
              fill: white,
              [Revision #ticket_revision],
            ),
          ),
        ),
      )
    }
  ]
}


// **====================================**
// ||          <<<<< MAIN >>>>>          ||
// **====================================**

#ticketTemplate(
  ticket_type,
  title: title,
  sub_title: sub_title,
  due_date_str: due_date_str,
  due_time_str: due_time_str,
  content: extra_content,
  uid_binary_code: uid_binary_code,
  uid_bit_size: uid_bit_size,
  ticket_revision: ticket_revision,
)


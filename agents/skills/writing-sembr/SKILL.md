---
name: writing-sembr
description: Apply semantic line breaks to prose in compatible text markup without changing rendered output.
---

# Semantic Line Breaks

Use SemBr to make source prose reflect units of thought
while leaving the reader-facing document unchanged.
Apply it only where vertical whitespace is otherwise insignificant.
Do not insert forced-break syntax such as HTML `<br>` merely to imitate SemBr.

A SemBr-only edit MUST NOT add, remove, or relocate blank lines,
trailing-space or backslash hard breaks, or forced-break markup.
It may only replace eligible inter-word spaces with ordinary single newlines
or reposition ordinary single newlines inside eligible prose.

## Workflow

1. Identify prose regions where a single newline is rendered like ordinary whitespace.
2. Exclude syntax-sensitive regions and constructs for languages listed below.
3. Break after sentences first, then at natural clause boundaries where useful.
   Read the prose aloud: a pause for emphasis or breath is usually a candidate.
   Restore sentences with arbitrary line breaks and then reform them using SemBr.
4. Prefer lines of at most 80 characters, but never exceeding 100 characters.
   Preserve syntax and meaning rather than forcing an arbitrary break.
   Exceed 80 characters when no genuine semantic boundary is available.
   - Do not split a determiner or modifier from its noun.
   - Do not split a subject from its finite verb.
   - Do not split an auxiliary from its verb.
   - Do not split a verb or preposition from a required complement.
   - Treat a restrictive relative clause as part of its noun phrase.
     Do not break between a noun and “that,” “which,” or “who” solely for width.
     (For example, retain “an importer that understands older projects”).
5. Render or build the document before and after when possible and compare the result.
   Review changes with `git diff --word-diff` when ordinary line diffs obscure the wording change.

## Normative Rules

The uppercase terms retain their RFC 2119 force.
These rules describe eligible and preferred boundaries;
they do not demand a break at every possible grammatical boundary.

1. A semantic line break MUST NOT alter the final rendered output.
2. A semantic line break SHOULD NOT alter the intended meaning.
3. A semantic line break MUST occur after a sentence punctuated by `.`, `!`, or `?`.
4. A semantic line break SHOULD occur after an independent clause punctuated by 
   `,`, `;`, `:`, or an em dash (`—`).
5. A semantic line break MAY occur after a dependent clause to clarify grammar
   or satisfy a line-length constraint.
   A break MAY occur before a subordinating conjunction such as “because” or
   “when” when it introduces a distinct trailing clause;
   prefer that boundary when the unsplit line would exceed 80 characters.
6. A semantic line break before an enumerated or itemized list is RECOMMENDED.
7. A semantic line break MAY occur after one or more list items
   to group related items or satisfy line-length constraints.
   When a comma-separated inline series exceeds 80 characters,
   breaks after complete items or parallel verb phrases SHOULD be preferred,
   while the final item remains attached to any shared predicate or complement.
   In an inline list with a shared trailing predicate or complement,
   the final item SHOULD NOT be stranded from that shared continuation
   solely to satisfy the line-length recommendation.
8. A semantic line break MUST NOT occur within a hyphenated word.
9. A semantic line break MAY occur before and after a hyperlink.
10. A semantic line break MAY occur before inline markup.
11. A maximum line length of 80 characters is RECOMMENDED.
12. A line MAY exceed that maximum when needed for a hyperlink, 
    code element, or other markup.

Rules 2 and 3 take priority when a candidate boundary has special meaning in the
active parser, extension, macro package, or block mode.

## Formats and Safe Scope

Edit prose conservatively.
Keep indentation unchanged, retain blank lines required by the format, 
and do not split tokens or delimiters.

### AsciiDoc

Practical extensions: `.adoc`, `.asciidoc`, `.asc`.

Apply SemBr to ordinary paragraph text,
where adjacent source lines are joined for rendering.
Preserve attribute entries, block titles and attributes, 
list markers and list continuation lines, table cells, comments, include directives, 
and delimited listing,  literal, source, passthrough, and verse content.
Do not add breaks where the `hardbreaks` option is active
or alter an explicit hard break ending in ` +`.
Break before an inline construct rather than inside an attribute reference,
macro, cross-reference, or inline delimiter pair.

### CommonMark and Markdown

Practical extensions: `.md`, `.markdown`.

Apply SemBr inside ordinary paragraphs.
Preserve blank-line paragraph boundaries, trailing-space or backslash hard
breaks, ATX and Setext headings, thematic breaks, block quotes, list markers,
link definitions, fenced and indented code, raw HTML, and front matter.
Treat tables, task lists, footnotes, directives, MDX, and other extensions as
syntax-sensitive unless their parser behavior is known.
Never split a code span, autolink, destination, title, or delimiter run.

### Org mode

Practical extension: `.org`.

Apply SemBr to ordinary paragraphs whose single newlines export as spaces.
Preserve headings, planning and property lines, drawers, directives, comments,
list markers and indentation, tables, footnotes, fixed-width lines, and block
boundaries.
Do not rebreak source, example, export, or verse blocks, and do not alter an
explicit `\\` line break.
Keep links, macros, timestamps, citations, LaTeX fragments, and emphasis markup
intact; break around them only after confirming identical export.

### reStructuredText

Practical extensions: `.rst`, `.rest`.

Apply SemBr to paragraph text while retaining its indentation level.
Preserve blank lines and indentation around lists, block quotes, directives,
field and option lists, comments, explicit markup, substitution definitions,
hyperlink targets, doctests, tables, and literal blocks introduced by `::`.
Do not rebreak line blocks beginning with `|`.
Keep roles, interpreted text, references, substitutions, and inline literals
intact.

### roff

Practical extensions: `.roff`, `.man`, and section-suffixed manual pages such as
`.1`, `.3`, `.5`, and `.8`.

Apply SemBr only to filled prose where the selected formatter and macro package
treat the input newline as fill whitespace.
Preserve control and macro lines beginning with `.` or `'`, macro arguments,
escape sequences, comments, equations, tables, and preformatted regions such as
`.nf`/`.fi` or `.EX`/`.EE`.
Roff formatters can recognize sentence endings at input-line boundaries and
change inter-sentence spacing.
Therefore compare formatter output when moving sentence punctuation to a line
end; if spacing changes, the region is not compatible as written and rule 2
forbids that edit.
Never insert or remove a roff escape merely to meet the 80-character
recommendation without verifying its output.

### Typst

Practical extension: `.typ`.

Apply SemBr in ordinary markup-mode prose where a single newline behaves as
inter-word whitespace.
Preserve blank-line paragraph breaks, headings, list and term markers, tables,
raw text, math, comments, labels, references, and explicit backslash line
breaks.
Do not split code expressions, function calls, arguments, strings, raw spans,
URLs, or markup delimiters.
Content blocks may contain prose, but edit only their markup-mode text and leave
surrounding code syntax intact.

## Practice Examples

- A sentence and a clarifying dependent-clause break:

    ```text
    All human beings are born free and equal in dignity and rights.
    They are endowed with reason and conscience
    and should act towards one another in a spirit of brotherhood.
    ```

    The second break helps distinguish the clause from “reason and conscience”
    without forcing a visible line break.

- A spaced em dash provides a safe visible-space boundary:

    ```text
    The food — which was delicious —
    reminded me of home.
    ```

- Do not make the analogous break next to unspaced dashes:

    ```text
    The food—which was delicious—reminded me of home.
    ```

    The same caution applies to a spaced versus unspaced en dash.

- Markdown can isolate a link when the resulting spaces are unchanged:

    ```markdown
    Read
    [the SemBr specification](https://sembr.org/)
    before editing.
    ```

- Prefer a line before a list, using the format's normal paragraph/list syntax:

    ```markdown
    Check these properties:

    - rendered output is unchanged;
    - meaning is unchanged; and
    - syntax remains valid.
    ```

- Keep short list items clustered on one line; balance across multiple lines:

    ```markdown
    The following light markup languages support semantic line breaks:
    AsciiDoc, CommonMark, Haddock, LaTeX, Markdown, MediaWiki,
    MultiMarkdown, OrgMode, restructuredText, roff, and Typst.
    ```

    Note that the full list is visually balanced between two lines.

- Break after long list items:

    ```markdown
    For a collaborator, semantic line breaks keep version control history focused,
    make it easier to identify grammatical mistakes,
    and allow the physical structure of text to reflect logical thoughts.
    ```

## Final Audit

- Verify that every true sentence ending in eligible prose has a line break.
- For every line over 80 characters, name each rejected clause, punctuation, or item boundary;
  retain the overrun only when every available boundary would damage syntax, meaning, or phrase integrity.
- Reject phrase-internal breaks made only to fit a target width.
- Confirm that paragraph boundaries, explicit hard breaks, forced-break markup,
  and rendered output are unchanged.

## Sources

- SemBr specification and FAQ: <https://sembr.org/>
- Brandon Rhodes, “Semantic Linefeeds”:
  <https://rhodesmill.org/brandon/2012/one-sentence-per-line/>
- RFC 2119 normative terms: <https://www.ietf.org/rfc/rfc2119.txt>

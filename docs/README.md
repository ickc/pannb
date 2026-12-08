---
title:	pannb—pandoc filter for ipynb
...

[![Documentation Status](https://readthedocs.org/projects/pannb/badge/?version=latest)](https://pannb.readthedocs.io/en/latest/?badge=latest&style=plastic)
[![Documentation Status](https://github.com/ickc/pannb/workflows/GitHub%20Pages/badge.svg)](https://ickc.github.io/pannb)

![GitHub Actions](https://github.com/ickc/pannb/workflows/Python%20package/badge.svg)
[![Coverage Status](https://codecov.io/gh/ickc/pannb/branch/main/graphs/badge.svg?branch=main)](https://codecov.io/github/ickc/pannb)
[![Coverage Status](https://coveralls.io/repos/ickc/pannb/badge.svg?branch=main&service=github)](https://coveralls.io/r/ickc/pannb)
[![Codacy Badge](https://app.codacy.com/project/badge/Grade/7e7a6e8e440149aaa6358884efa941b0)](https://www.codacy.com/gh/ickc/pannb/dashboard?utm_source=github.com&amp;utm_medium=referral&amp;utm_content=ickc/pannb&amp;utm_campaign=Badge_Grade)
[![Scrutinizer Status](https://img.shields.io/scrutinizer/quality/g/ickc/pannb/main.svg)](https://scrutinizer-ci.com/g/ickc/pannb/)
[![CodeClimate Quality Status](https://codeclimate.com/github/ickc/pannb/badges/gpa.svg)](https://codeclimate.com/github/ickc/pannb)

[![Supported versions](https://img.shields.io/pypi/pyversions/pannb.svg)](https://pypi.org/project/pannb)
[![Supported implementations](https://img.shields.io/pypi/implementation/pannb.svg)](https://pypi.org/project/pannb)
[![PyPI Wheel](https://img.shields.io/pypi/wheel/pannb.svg)](https://pypi.org/project/pannb)
[![PyPI Package latest release](https://img.shields.io/pypi/v/pannb.svg)](https://pypi.org/project/pannb)
[![GitHub Releases](https://img.shields.io/github/tag/ickc/pannb.svg?label=github+release)](https://github.com/ickc/pannb/releases)
[![Development Status](https://img.shields.io/pypi/status/pannb.svg)](https://pypi.python.org/pypi/pannb/)
[![Downloads](https://img.shields.io/pypi/dm/pannb.svg)](https://pypi.python.org/pypi/pannb/)
[![Commits since latest release](https://img.shields.io/github/commits-since/ickc/pannb/v0.1.3.svg)](https://github.com/ickc/pannb/compare/v0.1.3...main)
![License](https://img.shields.io/pypi/l/pannb.svg)

[![Conda Recipe](https://img.shields.io/badge/recipe-pannb-green.svg)](https://anaconda.org/conda-forge/pannb)
[![Conda Downloads](https://img.shields.io/conda/dn/conda-forge/pannb.svg)](https://anaconda.org/conda-forge/pannb)
[![Conda Version](https://img.shields.io/conda/vn/conda-forge/pannb.svg)](https://anaconda.org/conda-forge/pannb)
[![Conda Platforms](https://img.shields.io/conda/pn/conda-forge/pannb.svg)](https://anaconda.org/conda-forge/pannb)

# Introduction

Pandoc supports ipynb format. What this does is add support of

1. jupytext style yaml metadata block
2. filter out the Python code block
3. convert raw block to native pandoc AST, e.g.
    - if a cell outputs HTML, then it is an HTML raw block by default, meaning only HTML-like output formats contains these output cells. This filter convert them using pandoc itself to native pandoc AST so that any output formats will contains the same output.

These 3 filters are implemented as 3 individual functions, so that you can cherry-pick your own combinations (See [API doc](https://ickc.github.io/pannb/api/pannb/)). The command line program `pannb` have all 3 included.

# Figures from a notebook, in another document

`pannb-figure.lua` is a pandoc Lua filter of its own (it needs neither Python nor panflute; pandoc 3.1.1 or later). With [panclude](https://github.com/ickc/panclude), which reads the notebook, a document takes figures from a notebook's outputs:

``` markdown
![The fit, and its bands](#fig-bands){include="analysis.ipynb"}

::: {include="analysis.ipynb"}
![Several from one notebook](#fig-pairs){width=80%}

![The same as a bitmap](#fig-bands){type="image/png"}
:::
```

``` bash
pandoc -L panclude.lua -L pannb-figure.lua post.md -o post.html --extract-media=media
```

panclude puts the notebook's cells in the div (the first form is its shorthand for a div around the image). This filter then gives each image whose target is `#LABEL` the image of that cell's output, and drops the cells: what is left is an ordinary figure, its caption, identifier and attributes those written in the document.

- A cell is named by its identifier (`"id"` in the notebook), by a `#| label: LABEL` line at the top of its code, or by one of its tags; they are tried in that order. Where pandoc is run with `--default-image-extension` (Quarto sets one), its reader adds the extension to `#LABEL` as to any target without one: a label that names no cell is tried again without its extension.
- An output may come in several formats. `type="image/png"` (the notebook's own name for a format, its MIME type: also `image/svg+xml`, `image/jpeg`, `image/gif`, `application/pdf`) names one. Without it the filter takes the best for the format being written: SVG, PNG, JPEG, GIF, PDF for HTML and most others; PDF, PNG, JPEG first for LaTeX; PNG, JPEG first for docx, odt and pptx.
- The size the notebook records for the output is kept unless the image gives a `width` or `height`.
- When there is no such cell, image or format, the image is left as it was, with a warning (`--fail-if-warnings` makes it an error).
- A notebook included whole, in a div with no such image, is left alone.

The filter reads no file, runs no program and calls no reader: it only rearranges what panclude put in the document, so it is as safe as the document.

# Example

See [example.ipynb](https://github.com/ickc/pannb/blob/main/docs/example.ipynb) for the input notebook and its [output without the filter](https://ickc.github.io/pannb/example/) and [output with the filter](https://ickc.github.io/pannb/example-output/).

# Supported pandoc versions

pandoc versioning semantics is [MAJOR.MAJOR.MINOR.PATCH](https://pvp.haskell.org) and panflute's is MAJOR.MINOR.PATCH. Below we shows matching versions of pandoc that pannb supports, in descending order. Only major version is shown as long as the minor versions doesn't matter.

| pannb | panflute version | supported pandoc versions | supported pandoc API versions |
| ----- | ---------------- | ------------------------- | ----------------------------- |
| 0.1.2 | 2.1.3            | 2.17.x                    | 1.22.1                        |
| 0.1.1 | 2.1.3            | 2.15–2.16.x               | 1.22–1.22.1                   |
| 0.1.0 | 2.1              | 2.11.2—2.14.x             | 1.22                          |

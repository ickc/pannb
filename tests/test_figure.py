"""pannb-figure.lua, run by pandoc on a document as panclude leaves it.

tests/figure/input.native is tests/figure/doc.md after panclude
(`pandoc -L panclude.lua doc.md -t native`, in that directory), so that
these tests need pandoc alone. expected.native is what the filter makes
of it when the output format is one it has no preference for.
"""

import json
import pathlib
import subprocess
import tempfile
import unittest

HERE = pathlib.Path(__file__).parent / "figure"
FILTER = pathlib.Path(__file__).parent.parent / "pannb-figure.lua"

PNG = "7e1d1baee823d5e715489481afbf20a8f1c06ba7.png"
SVG_ONE = "36ca0fff743806d857356dd84e3bcc37b5cb72fa.svg"
SVG_TWO = "3443c4612b35010189e06638b807723c6ab2db65.svg"


def run(*args):
    return subprocess.run(["pandoc", *args], cwd=HERE, capture_output=True, text=True, check=True)


def pandoc(*args):
    return run(*args).stdout


FORMATS = pandoc("--list-output-formats").split()


def blocks(native_file, *args):
    return json.loads(pandoc("-f", "native", native_file, "-t", "json", *args))["blocks"]


def images(node, found=None):
    """Every image's target, in document order."""
    found = [] if found is None else found
    if isinstance(node, dict):
        if node.get("t") == "Image":
            found.append(node["c"][2][0])
        for value in node.values():
            images(value, found)
    elif isinstance(node, list):
        for value in node:
            images(value, found)
    return found


def cells(node):
    """The number of notebook cells (divs of the class `cell`) in a tree."""
    if isinstance(node, dict):
        own = int(node.get("t") == "Div" and "cell" in node["c"][0][1])
        return own + sum(cells(value) for value in node.values())
    if isinstance(node, list):
        return sum(cells(value) for value in node)
    return 0


def filtered(to, source="input.native"):
    """The document after the filter, when pandoc writes the format `to`."""
    with tempfile.TemporaryDirectory() as tmp:
        # a second filter keeps the AST the first one made: pandoc then writes `to`
        keep = pathlib.Path(tmp) / "keep.lua"
        out = pathlib.Path(tmp) / "ast.json"
        keep.write_text(
            "function Pandoc(doc)\n"
            f"  local f = assert(io.open({json.dumps(str(out))}, 'w'))\n"
            "  f:write(pandoc.write(doc, 'json'))\n"
            "  f:close()\n"
            "end\n"
        )
        log = pathlib.Path(tmp) / "log.json"
        done = run("-f", "native", str(source), "-L", str(FILTER), "-L", str(keep), "-t", to, "-o", str(pathlib.Path(tmp) / "out"), f"--log={log}")
        # the filter's warnings are in pandoc's log, or, before pandoc 3.2, on standard error
        warnings = [entry.get("message", entry.get("pretty")) for entry in json.loads(log.read_text()) if entry["verbosity"] == "WARNING"]
        warnings += [line for line in done.stderr.splitlines() if line.startswith("[WARNING] pannb-figure")]
        return json.loads(out.read_text())["blocks"], warnings


class TestFigure(unittest.TestCase):
    def test_document(self):
        got, _ = filtered("native")
        self.assertEqual(got, blocks("expected.native"))

    def test_warnings(self):
        _, warnings = filtered("native")
        ours = [w for w in warnings if "pannb-figure" in w]
        self.assertEqual(
            [w[w.index("pannb-figure") :] for w in ours],
            [
                'pannb-figure: no cell is named "fig-nothing"',
                'pannb-figure: the cell "fig-none" has no output with an image',
                'pannb-figure: the cell "fig-two" has no output of type "image/png"',
                'pannb-figure: the cell "fig-one" has no output of type "text/html"',
            ],
        )

    def test_format_by_output(self):
        # the first image has a PNG and an SVG; the next two an SVG only
        for to, first in (("html", SVG_ONE), ("typst", SVG_ONE), ("latex", PNG), ("beamer", PNG), ("docx", PNG), ("odt", PNG)):
            if to not in FORMATS:  # typst: from pandoc 3.1.2
                continue
            with self.subTest(to=to):
                got, _ = filtered(to)
                self.assertEqual(images(got)[:3], [first, SVG_TWO, SVG_TWO])

    def test_default_image_extension(self):
        # pandoc's reader adds --default-image-extension to "#LABEL" too
        text = (HERE / "input.native").read_text()
        with tempfile.TemporaryDirectory() as tmp:
            source = pathlib.Path(tmp) / "input.native"
            for label in ("fig-one", "fig-two", "fig-three"):
                text = text.replace(f'"#{label}"', f'"#{label}.png"')
            source.write_text(text)
            got, warnings = filtered("native", source)
        expected = blocks("expected.native")
        self.assertEqual(images(got)[:5], images(expected)[:5])
        self.assertTrue(any('no cell is named "fig-nothing"' in w for w in warnings))

    def test_the_whole_notebook_is_left(self):
        before = blocks("input.native")
        got, _ = filtered("native")
        self.assertEqual(got[-1], before[-1])

    def test_cells_are_dropped_where_a_figure_is_asked(self):
        got, _ = filtered("native")
        self.assertEqual(cells(got[:-1]), 0)
        self.assertGreater(cells(got[-1:]), 0)


if __name__ == "__main__":
    unittest.main()

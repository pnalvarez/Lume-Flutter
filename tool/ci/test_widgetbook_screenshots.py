import unittest

import widgetbook_screenshots as w

SOURCE = """import 'package:flutter/material.dart';

@widgetbook.UseCase(
  path: '[Lume]/[Screens]/Merge',
  name: 'Loading',
  type: MergeBody,
)
Widget mergeBodyLoading(BuildContext context) {
  return const MergeBody();
}

@widgetbook.UseCase(name: 'Showcase', type: StatChip)
Widget statChipShowcase(BuildContext context) {
  return const StatChip();
}

@widgetbook.UseCase(
  path: "[Lume]/[Merge]/Tokens/",
  name: "Cell states",
  type: _TokenSection,
)
Widget cells(BuildContext context) => const SizedBox();
"""


class FindUseCasesTest(unittest.TestCase):
    def test_reads_path_and_name(self):
        cases = w.find_use_cases(SOURCE, "a.dart")
        self.assertEqual(
            [c.widgetbook_path for c in cases],
            ["[Lume]/[Screens]/Merge/Loading", None,
             "[Lume]/[Merge]/Tokens/Cell states"],
        )
        self.assertEqual(cases[0].file, "a.dart")

    def test_a_case_without_path_has_no_widgetbook_path(self):
        self.assertIsNone(w.find_use_cases(SOURCE)[1].path)

    def test_spans_run_to_the_next_annotation(self):
        first, second, third = w.find_use_cases(SOURCE)
        self.assertEqual(first.start, 3)
        self.assertEqual(first.end, second.start - 1)
        self.assertEqual(third.end, SOURCE.count("\n") + 1)

    def test_an_annotation_without_a_name_is_ignored(self):
        self.assertEqual(
            w.find_use_cases("@widgetbook.UseCase(type: A)\nWidget a() => b;"),
            [],
        )


class AddedLinesTest(unittest.TestCase):
    def test_collects_added_ranges(self):
        diff = (
            "diff --git a/x b/x\n--- a/x\n+++ b/x\n"
            "@@ -1,0 +2,3 @@\n+a\n+b\n+c\n"
            "@@ -10 +12 @@\n-old\n+new\n"
            "@@ -20,2 +22,0 @@\n-gone\n-gone\n"
        )
        self.assertEqual(w.added_lines(diff), {2, 3, 4, 12})

    def test_empty_diff(self):
        self.assertEqual(w.added_lines(""), set())


class TouchedTest(unittest.TestCase):
    def test_only_cases_with_changed_lines(self):
        cases = w.find_use_cases(SOURCE)
        # A line inside the second use case's builder.
        line = cases[1].start + 2
        self.assertEqual(w.touched(cases, {line}), [cases[1]])
        self.assertEqual(w.touched(cases, {1}), [])
        self.assertEqual(len(w.touched(cases, {cases[0].start, line})), 2)


class SlugTest(unittest.TestCase):
    def test_slug_is_file_safe(self):
        self.assertEqual(
            w.slug("[Lume]/[Merge]/Tokens/Cell states"),
            "lume-merge-tokens-cell-states",
        )
        self.assertEqual(w.slug("///"), "shot")


if __name__ == "__main__":
    unittest.main()

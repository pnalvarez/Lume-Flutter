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

Widget helperAfterTheLastUseCase() {
  return const SizedBox();
}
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

    def test_a_span_ends_with_its_function(self):
        lines = SOURCE.split("\n")
        first, second, third = w.find_use_cases(SOURCE)
        self.assertEqual(first.start, 3)
        self.assertEqual(lines[first.end - 1], "}")  # block body
        self.assertEqual(first.end, 10)
        self.assertEqual(second.end, 15)
        self.assertGreater(third.end, third.start + 3)  # arrow body
        self.assertTrue(lines[third.end - 1].endswith("SizedBox();"))

    def test_a_helper_after_the_last_use_case_is_not_part_of_it(self):
        third = w.find_use_cases(SOURCE)[2]
        helper_line = SOURCE.split("\n").index(
            "Widget helperAfterTheLastUseCase() {") + 1
        self.assertLess(third.end, helper_line)
        self.assertEqual(w.touched([third], {helper_line + 1}), [])

    def test_parentheses_inside_strings_are_part_of_the_value(self):
        source = (
            "@widgetbook.UseCase(\n"
            "  path: '[Lume]/[Screens]/Merge (beta)',\n"
            "  name: 'Default (loading)',\n"
            "  type: MergeBody,\n"
            ")\n"
            "Widget a(BuildContext context) => const MergeBody();\n"
        )
        (case,) = w.find_use_cases(source)
        self.assertEqual(
            case.widgetbook_path,
            "[Lume]/[Screens]/Merge (beta)/Default (loading)",
        )

    def test_an_escaped_quote_does_not_end_the_string(self):
        source = (
            "@widgetbook.UseCase(path: 'A', name: 'It\\'s (ok)', type: T)\n"
            "Widget a() => b;\n"
        )
        (case,) = w.find_use_cases(source)
        self.assertEqual(case.name, "It's (ok)")

    def test_an_annotation_that_never_closes_is_reported_not_dropped(self):
        (case,) = w.find_use_cases("@widgetbook.UseCase(path: 'A', name: 'B'\n")
        self.assertIsNone(case.widgetbook_path)
        self.assertIn("line 1", case.label)

    def test_an_annotation_without_a_name_is_reported_not_dropped(self):
        (case,) = w.find_use_cases(
            "@widgetbook.UseCase(type: A)\nWidget a() => b;", "x.dart"
        )
        self.assertIsNone(case.widgetbook_path)
        self.assertEqual(case.label, "x.dart: line 1")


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

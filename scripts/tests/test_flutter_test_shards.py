import importlib.util
import pathlib
import re
import unittest

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("shards", HERE.parent / "flutter-test-shards.py")
shards = importlib.util.module_from_spec(spec)
spec.loader.exec_module(shards)


class Shards(unittest.TestCase):
    files = [f"test/{c}_test.dart" for c in "abcdefg"]

    def split(self, total):
        return [shards.part(self.files, n, total) for n in range(1, total + 1)]

    def test_parts_add_up_to_everything(self):
        for total in range(1, 8):
            self.assertEqual(shards.problems(self.files, self.split(total)), [])

    def test_empty_part_is_red(self):
        self.assertIn("часть 8 пустая", shards.problems(self.files, self.split(8)))

    def test_file_in_two_parts_is_red(self):
        parts = self.split(3)
        parts[0].append(parts[1][0])
        self.assertEqual(shards.problems(self.files, parts), [f"в двух частях: {parts[1][0]}"])

    def test_lost_file_is_red(self):
        parts = self.split(3)
        lost = parts[2].pop()
        self.assertEqual(shards.problems(self.files, parts), [f"ни в одной части: {lost}"])

    def test_workflow_runs_every_part(self):
        """Матрица и --total обязаны сходиться: лишняя пятёрка теряет часть молча."""
        text = (HERE.parents[1] / ".github/workflows/flutter-pilot.yml").read_text()
        matrix = [int(n) for n in re.search(r"part: \[([\d, ]+)\]", text).group(1).split(",")]
        totals = {int(n) for n in re.findall(r"flutter-test-shards\.py --total (\d+)", text)}
        self.assertEqual(totals, {len(matrix)})
        self.assertEqual(matrix, list(range(1, len(matrix) + 1)))


if __name__ == "__main__":
    unittest.main()

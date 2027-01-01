import importlib.util
import pathlib
import unittest

HERE = pathlib.Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location("retry", HERE.parent / "retry-no-runner.py")
retry = importlib.util.module_from_spec(spec)
spec.loader.exec_module(retry)

LOST = "The job was not acquired by Runner of type hosted even after multiple attempts"


def job(number, conclusion, steps=0):
    return {"id": number, "conclusion": conclusion, "steps": [{}] * steps}


class Retry(unittest.TestCase):
    def check(self, jobs, notes, want):
        self.assertEqual(retry.decide(jobs, lambda i: notes.get(i, [])), want)

    def test_only_job_without_a_machine(self):
        self.check([job(1, "success", 9), job(2, "cancelled"), job(3, "skipped")], {2: [LOST]}, "2")

    def test_two_jobs_without_a_machine(self):
        self.check([job(1, "cancelled"), job(2, "cancelled")], {1: [LOST], 2: [LOST]}, "failed")

    def test_real_failure_stays_red(self):
        self.check([job(1, "failure", 29)], {1: ["Process completed with exit code 1."]}, "no")

    def test_real_failure_next_to_a_lost_machine_stays_red(self):
        self.check([job(1, "failure", 29), job(2, "cancelled")], {2: [LOST]}, "no")

    def test_plain_cancel_is_not_repeated(self):
        self.check([job(1, "cancelled")], {1: ["The run was canceled by @someone."]}, "no")

    def test_green_run_is_not_repeated(self):
        self.check([job(1, "success", 9)], {}, "no")


if __name__ == "__main__":
    unittest.main()

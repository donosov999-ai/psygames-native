import importlib.util
import tempfile
import unittest
import zipfile
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / 'check_android_reminder_icon.py'
spec = importlib.util.spec_from_file_location('check_android_reminder_icon', SCRIPT)
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)

ICON = 'base/res/drawable/ic_reminder.xml'


class ReminderIconTest(unittest.TestCase):
    def package(self, files):
        folder = tempfile.TemporaryDirectory()
        self.addCleanup(folder.cleanup)
        path = Path(folder.name) / 'app.zip'
        with zipfile.ZipFile(path, 'w') as package:
            for name, data in files.items():
                package.writestr(name, data)
        return str(path)

    def test_icon_in_place(self):
        aab = self.package({'base/resources.pb': gate.BUNDLE_ENTRY, ICON: b'x' * 900})
        self.assertEqual(gate.main([aab]), 0)

    def test_icon_dropped(self):
        self.assertEqual(gate.main([self.package({'base/resources.pb': b'..launch..'})]), 1)

    def test_source_path_is_not_an_icon(self):
        # Так выглядела таблица AAB 2.75.26: значка нет, путь к исходнику остался.
        path = b'app-main-40:/drawable/ic_reminder.xml\0'
        self.assertEqual(gate.main([self.package({'base/resources.pb': path})]), 1)
        self.assertEqual(gate.main([self.package({'resources.arsc': path})]), 1)

    def test_entry_kept_but_file_dropped(self):
        aab = self.package({'base/resources.pb': gate.BUNDLE_ENTRY})
        self.assertEqual(gate.main([aab]), 1)

    def test_file_replaced_by_stub(self):
        aab = self.package({'base/resources.pb': gate.BUNDLE_ENTRY, ICON: b'x' * 60})
        self.assertEqual(gate.main([aab]), 1)

    def test_apk_table_in_both_encodings(self):
        for entry in gate.APK_ENTRIES:
            self.assertEqual(gate.main([self.package({'resources.arsc': b'..' + entry})]), 0)
        self.assertEqual(gate.main([self.package({'resources.arsc': b'..'})]), 1)

    def test_one_bad_package_fails_the_pair(self):
        good = self.package({'resources.arsc': gate.APK_ENTRIES[0]})
        bad = self.package({'resources.arsc': b'nothing'})
        self.assertEqual(gate.main([good, bad]), 1)

    def test_unreadable_package(self):
        self.assertEqual(gate.main([self.package({'other': b''})]), 1)
        self.assertEqual(gate.main(['/nonexistent.aab']), 1)


if __name__ == '__main__':
    unittest.main()

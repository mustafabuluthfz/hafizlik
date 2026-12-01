import pathlib
import unittest

class BuildSourceTest(unittest.TestCase):
    def test_checkout_only_and_manual_signing(self):
        workflow = pathlib.Path('.github/workflows/build.yml').read_text()
        self.assertNotIn('git archive FETCH_HEAD', workflow)
        self.assertNotIn('startsWith(github.event.head_commit.message', workflow)
        self.assertIn('sha256sum -c SOURCE.sha256', workflow)
        self.assertIn('sha256sum -c unified_source/MODELS.sha256', workflow)
        self.assertIn("github.event_name == 'workflow_dispatch' && inputs.sign_release == true", workflow)

if __name__ == '__main__':
    unittest.main()

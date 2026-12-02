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

    def test_candidate_replaces_stale_tree(self):
        workflow = pathlib.Path('.github/workflows/build.yml').read_text()
        candidate = workflow.split('version-source-candidate:', 1)[1]
        remove = candidate.index('rm -rf unified_source')
        copy = candidate.index('cp -a "$RUNNER_TEMP/source-tree/." unified_source/')
        verify = candidate.index('(cd unified_source && sha256sum -c SOURCE.sha256)')
        stage = candidate.index('git add -f unified_source')
        self.assertLess(remove, copy)
        self.assertLess(copy, verify)
        self.assertLess(verify, stage)

if __name__ == '__main__':
    unittest.main()

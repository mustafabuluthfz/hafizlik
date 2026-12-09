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

    def test_snapshot_rerun_checks_existing_branch_without_force(self):
        workflow = pathlib.Path('.github/workflows/build.yml').read_text()
        candidate = workflow.split('version-source-candidate:', 1)[1]
        self.assertIn('git ls-remote --exit-code --heads origin "$branch"', candidate)
        self.assertIn('git diff --exit-code FETCH_HEAD HEAD -- unified_source', candidate)
        self.assertNotIn('git push --force', candidate)
        self.assertLess(candidate.index('git diff --exit-code FETCH_HEAD HEAD -- unified_source'),
                        candidate.index('git push origin "HEAD:refs/heads/$branch"'))

    def test_model_downloads_are_checked_before_flutter(self):
        workflow = pathlib.Path('.github/workflows/build.yml').read_text()
        self.assertLess(workflow.index('sha256sum -c unified_source/MODELS.sha256'),
                        workflow.index('flutter pub get'))
        self.assertLess(workflow.index('flutter test'),
                        workflow.index('flutter build apk --release'))
        self.assertLess(workflow.index('flutter build apk --release'),
                        workflow.index('"$APKSIGNER" sign'))

if __name__ == '__main__':
    unittest.main()

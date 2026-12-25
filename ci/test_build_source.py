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

    def test_permanent_signing_requires_source_bound_real_tests(self):
        workflow = pathlib.Path('.github/workflows/build.yml').read_text()
        gate = workflow.split('name: Gerçek cihaz ve ses testi onayını doğrula', 1)[1].split('name: Kalıcı uygulama anahtarı', 1)[0]
        self.assertIn("github.event_name == 'workflow_dispatch' && inputs.sign_release == true", gate)
        self.assertIn('sha256sum unified_source/SOURCE.sha256', gate)
        self.assertIn('source_manifest_sha256=$SOURCE_DIGEST', gate)
        self.assertIn("grep -Fx 'real_device_test=passed'", gate)
        self.assertIn("grep -Fx 'real_audio_test=passed'", gate)
        self.assertIn('set -euo pipefail', gate)
        self.assertLess(workflow.index('flutter build apk --release'),
                        workflow.index('name: Gerçek cihaz ve ses testi onayını doğrula'))
        self.assertLess(workflow.index('name: Gerçek cihaz ve ses testi onayını doğrula'),
                        workflow.index('"$APKSIGNER" sign'))

    def test_no_non_commercial_speech_model(self):
        # Quran-Lab modeli ücret ve reklamı yasaklar; geri eklenmesin.
        for f in ('.github/workflows/build.yml', '.github/workflows/gelistirme.yml',
                  'unified_source/MODELS.sha256', 'unified_source/pubspec.yaml'):
            self.assertNotIn('zipformer_p', pathlib.Path(f).read_text())
            self.assertNotIn('quran_lab', pathlib.Path(f).read_text())
        self.assertFalse(pathlib.Path('unified_source/assets/quran_lab').exists())

if __name__ == '__main__':
    unittest.main()

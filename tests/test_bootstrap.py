import re
from pathlib import Path
from unittest import TestCase, main


ROOT = Path(__file__).resolve().parents[1]
INSTALL = ROOT / "install.sh"


class BootstrapScriptTests(TestCase):
    def script(self) -> str:
        return INSTALL.read_text(encoding="utf-8")

    def test_script_is_private_repo_bootstrap_without_embedded_secrets(self):
        text = self.script()

        self.assertIn("#!/usr/bin/env bash", text)
        self.assertIn("set -Eeuo pipefail", text)
        self.assertIn("github.com-remna-multi-panel", text)
        self.assertIn("git@${GITHUB_HOST_ALIAS}:${OWNER}/${REPO}.git", text)
        self.assertIn("/root/.ssh/remna-multi-panel_deploy", text)
        self.assertIn("HostKeyAlias github.com", text)
        self.assertIn("ssh-keygen -t ed25519", text)
        self.assertIn("Deploy Keys", text)
        self.assertIn("read -r -p", text)
        self.assertNotRegex(text, re.compile(r"ghp_[A-Za-z0-9_]+"))
        self.assertNotIn("GITHUB_PERSONAL_ACCESS_TOKEN", text)

    def test_script_can_clone_update_and_install_menu_wrapper(self):
        text = self.script()

        self.assertIn("git clone", text)
        self.assertIn("git pull --ff-only", text)
        self.assertIn("python3 rn-manager.py install-menu", text)
        self.assertIn("exec menu", text)
        self.assertIn("GIT_SSH_COMMAND", text)
        self.assertIn("git remote set-url origin", text)


if __name__ == "__main__":
    main()

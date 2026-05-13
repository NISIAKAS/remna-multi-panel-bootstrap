# Remna Multi Panel Bootstrap

Public bootstrap installer for the private `NISIAKAS/remna-multi-panel` repo.

Run on a new server as root:

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/NISIAKAS/remna-multi-panel-bootstrap/main/install.sh)
```

The installer does not contain secrets. It generates a read-only SSH deploy key
on the server, shows the public key, waits until you add it to GitHub Deploy
Keys for the private repo, then clones or updates `/opt/remna-multi-panel` and
installs the global `menu` command. It also writes a dedicated SSH host alias
to `/root/.ssh/config`, so repeat `git pull --ff-only` commands inside the
private repo can use the deploy key without extra flags.

For repeat runs, use the same command. If the repo is already cloned and the
deploy key still has access, the installer runs `git pull --ff-only` and
reinstalls the `menu` wrapper. Running the bootstrap command is still the
safest update path on fresh or partially configured servers.

Useful overrides:

```bash
REPO_DIR=/opt/remna-multi-panel RUN_MENU=0 bash install.sh
KEY_PATH=/root/.ssh/remna-multi-panel_deploy bash install.sh
```

Validation:

```bash
python -m unittest tests/test_bootstrap.py
```

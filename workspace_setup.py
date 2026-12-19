#!/usr/bin/env python3
import os
import shutil
import subprocess
import sys

CACHE_DIR = os.path.expanduser("~/.cache/embed_workspace")
REPO_DIR = os.path.expanduser("~/projects/embed_workspace")
REPO_URL = "https://github.com/4zo4/EmbedWorkspace"

def clone_repo():
    if not os.path.exists(os.path.join(CACHE_DIR, ".git")):
        if os.path.exists(CACHE_DIR):
            shutil.rmtree(CACHE_DIR)
        os.makedirs(os.path.dirname(CACHE_DIR), exist_ok=True)
        subprocess.run(
            ["git", "clone", "-q", "--depth=1", REPO_URL, CACHE_DIR],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=True,
        )
    else:
        subprocess.run(
            ["git", "-C", CACHE_DIR, "pull", "-q", "--ff-only"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            check=False,
        )

def copy_repo():
    os.makedirs(os.path.dirname(CACHE_DIR), exist_ok=True)
    shutil.copytree(
        REPO_DIR,
        CACHE_DIR,
        dirs_exist_ok=True,
        ignore=shutil.ignore_patterns(".git", "__pycache__"),
    )

if __name__ == "__main__":
    if os.path.exists(REPO_DIR):
        copy_repo()
    else:
        clone_repo()
    sys.path.insert(0, CACHE_DIR)
    from workspace_backend import workspace_setup
    project_root = os.path.dirname(os.path.abspath(__file__))
    workspace_setup(project_root)

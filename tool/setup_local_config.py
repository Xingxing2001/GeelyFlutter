#!/usr/bin/env python3
"""Create empty local configuration files without replacing existing settings."""
from pathlib import Path
import shutil
root = Path(__file__).resolve().parent.parent
for example, target in [
    ('assets/connection.example.json', 'assets/connection.json'),
    ('assets/maps/config.example.json', 'assets/maps/config.json'),
]:
    path = root / target
    if not path.exists():
        shutil.copyfile(root / example, path)
        print(f'Created {target}; fill in your authorized configuration before use.')
    else:
        print(f'Kept existing {target}.')

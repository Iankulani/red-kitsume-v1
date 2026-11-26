#!/usr/bin/env python3
"""
RED-KITSUME-V1 - Dependency Checker
Verifies all required and optional dependencies are installed.
"""

import sys
import subprocess
import importlib
from typing import Tuple, List, Dict

# ANSI colors (Windows-safe)
if sys.platform == 'win32':
    try:
        import ctypes
        kernel32 = ctypes.windll.kernel32
        kernel32.SetConsoleMode(kernel32.GetStdHandle(-11), 7)
    except:
        pass

class C:
    RED = '\033[91m'
    GREEN = '\033[92m'
    YELLOW = '\033[93m'
    BLUE = '\033[94m'
    CYAN = '\033[96m'
    BOLD = '\033[1m'
    RESET = '\033[0m'


# Dependency definitions: (import_name, pip_name, required, min_version)
DEPENDENCIES = [
    # Core
    ("requests", "requests", True, "2.31.0"),
    ("matplotlib", "matplotlib", True, "3.7.0"),
    ("numpy", "numpy", True, "1.24.0"),
    ("seaborn", "seaborn", False, "0.12.0"),
    ("reportlab", "reportlab", True, "4.0.0"),
    # Platforms
    ("discord", "discord.py", False, "2.3.0"),
    ("telegram", "python-telegram-bot", False, "20.0"),
    ("slack_sdk", "slack-sdk", False, "3.23.0"),
    ("google.oauth2", "google-auth", False, "2.23.0"),
    ("googleapiclient", "google-api-python-client", False, "2.100.0"),
    # Web
    ("flask", "flask", True, "3.0.0"),
    ("flask_cors", "flask-cors", True, "4.0.0"),
    # Network
    ("scapy", "scapy", False, "2.5.0"),
    # Utilities
    ("dotenv", "python-dotenv", False, "1.0.0"),
    ("PIL", "Pillow", False, "10.0.0"),
]


def parse_version(v: str) -> Tuple[int, ...]:
    """Parse a version string into a tuple of ints."""
    parts = []
    for p in v.split("."):
        num = ""
        for ch in p:
            if ch.isdigit():
                num += ch
            else:
                break
        parts.append(int(num) if num else 0)
    return tuple(parts)


def check_module(import_name: str) -> Tuple[bool, str]:
    """Check if a module can be imported and get its version."""
    try:
        mod = importlib.import_module(import_name)
        version = getattr(mod, "__version__", None)
        if version is None:
            # Try common alternatives
            version = getattr(mod, "version", "unknown")
            if hasattr(version, "__version__"):
                version = version.__version__
            elif not isinstance(version, str):
                version = "unknown"
        return True, str(version)
    except ImportError:
        return False, ""
    except Exception as e:
        return False, f"error: {e}"


def main() -> int:
    print(f"\n{C.BOLD}{C.CYAN}{'='*70}{C.RESET}")
    print(f"{C.BOLD}{C.CYAN}  RED-KITSUME-V1 - Dependency Verification{C.RESET}")
    print(f"{C.BOLD}{C.CYAN}{'='*70}{C.RESET}\n")

    print(f"Python: {sys.version.split()[0]}")
    print(f"Platform: {sys.platform}\n")

    missing_required: List[str] = []
    missing_optional: List[str] = []
    outdated: List[str] = []

    for import_name, pip_name, required, min_version in DEPENDENCIES:
        ok, version = check_module(import_name)
        status = f"{C.GREEN}✓ OK{C.RESET}"
        info = ""

        if not ok:
            if required:
                status = f"{C.RED}✗ MISSING (REQUIRED){C.RESET}"
                missing_required.append(pip_name)
            else:
                status = f"{C.YELLOW}⚠ MISSING (optional){C.RESET}"
                missing_optional.append(pip_name)
        else:
            if version != "unknown" and version:
                info = f" v{version}"
                try:
                    if parse_version(version) < parse_version(min_version):
                        status = f"{C.YELLOW}⚠ OUTDATED{C.RESET}"
                        info += f" (need ≥{min_version})"
                        outdated.append(f"{pip_name}>={min_version}")
                except Exception:
                    pass
            else:
                info = " (version unknown)"

        print(f"  {status:35} {pip_name:35}{info}")

    print(f"\n{C.BOLD}{'─'*70}{C.RESET}")

    if missing_required:
        print(f"\n{C.RED}{C.BOLD}Missing REQUIRED packages:{C.RESET}")
        for p in missing_required:
            print(f"  - {p}")

    if missing_optional:
        print(f"\n{C.YELLOW}Missing OPTIONAL packages (features will degrade):{C.RESET}")
        for p in missing_optional:
            print(f"  - {p}")

    if outdated:
        print(f"\n{C.YELLOW}Outdated packages:{C.RESET}")
        for p in outdated:
            print(f"  - {p}")

    print(f"\n{C.BOLD}{'─'*70}{C.RESET}")

    if missing_required or outdated:
        print(f"\n{C.BOLD}To fix, run:{C.RESET}")
        print(f"  pip install --upgrade " + " ".join(missing_required + outdated))
        print(f"\nOr install everything:")
        print(f"  pip install -r requirements.txt\n")
        return 1

    if missing_optional:
        print(f"\n{C.YELLOW}All required dependencies satisfied.{C.RESET}")
        print(f"Optional packages missing — some features may be disabled.\n")
        return 0

    print(f"\n{C.GREEN}{C.BOLD}✓ All dependencies satisfied!{C.RESET}\n")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("\nInterrupted.")
        sys.exit(130)

#!/usr/bin/env python3
"""
RED-KITSUME-V1 - Command Testing Suite
Tests all CLI/platform commands without external dependencies.
"""

import sys
import os
import tempfile
import shutil
import json
import unittest
from unittest.mock import patch, MagicMock
from pathlib import Path

# Ensure we can import the main module
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


class Colors:
    GREEN = '\033[92m'
    RED = '\033[91m'
    YELLOW = '\033[93m'
    CYAN = '\033[96m'
    BOLD = '\033[1m'
    RESET = '\033[0m'


class TestCommandProcessor(unittest.TestCase):
    """Test the CommandProcessor class across all commands."""

    @classmethod
    def setUpClass(cls):
        cls.tmpdir = tempfile.mkdtemp(prefix="rk_test_")
        try:
            from red_kitsume import Config, DatabaseManager, IPAnalysisEngine, CommandProcessor
            cls.Config = Config
            cls.DatabaseManager = DatabaseManager
            cls.IPAnalysisEngine = IPAnalysisEngine
            cls.CommandProcessor = CommandProcessor
            cls.available = True
        except Exception as e:
            print(f"{Colors.YELLOW}⚠ Cannot import red_kitsume: {e}{Colors.RESET}")
            cls.available = False

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmpdir, ignore_errors=True)

    def setUp(self):
        if not self.available:
            self.skipTest("red_kitsume module not importable")
        self.config = self.Config()
        self.config.enable_packet_capture = False
        self.db = self.DatabaseManager(db_path=os.path.join(self.tmpdir, "test.db"))
        self.engine = self.IPAnalysisEngine(self.config)
        self.engine.db = self.db
        self.processor = self.CommandProcessor(self.engine, self.config)
        self.processor.db = self.db

    def _run(self, cmd, args=None, platform="cli"):
        return self.processor.process_command(
            platform=platform, user_id="test_user",
            user_name="tester", command=cmd, args=args or []
        )

    # --- Help / status ---
    def test_help(self):
        r = self._run("help")
        self.assertTrue(r["success"])
        self.assertIn("RED-KITSUME", r["message"])

    def test_status(self):
        r = self._run("status")
        self.assertTrue(r["success"])
        self.assertIn("Status", r["message"])

    def test_stats(self):
        r = self._run("stats")
        self.assertTrue(r["success"])

    # --- Block / unblock ---
    def test_block_valid_ip(self):
        r = self._run("block", ["1.2.3.4", "test reason"])
        self.assertTrue(r["success"])
        self.assertTrue(self.db.is_ip_blocked("1.2.3.4"))

    def test_block_invalid_ip(self):
        r = self._run("block", ["not-an-ip"])
        self.assertFalse(r["success"])

    def test_block_no_args(self):
        r = self._run("block", [])
        self.assertFalse(r["success"])

    def test_unblock(self):
        self.db.block_ip("5.6.7.8", "test", "tester")
        r = self._run("unblock", ["5.6.7.8"])
        self.assertTrue(r["success"])
        self.assertFalse(self.db.is_ip_blocked("5.6.7.8"))

    def test_blocked_list(self):
        self.db.block_ip("9.9.9.9", "test", "tester")
        r = self._run("blocked")
        self.assertTrue(r["success"])
        self.assertIn("9.9.9.9", r["message"])

    # --- Threats ---
    def test_threats_empty(self):
        r = self._run("threats")
        self.assertTrue(r["success"])
        self.assertIn("No threats", r["message"])

    def test_threats_with_filter(self):
        r = self._run("threats", ["critical"])
        self.assertTrue(r["success"])

    # --- Quick scan ---
    def test_quick_no_args(self):
        r = self._run("quick", [])
        self.assertFalse(r["success"])

    # --- Scan ---
    def test_scan_no_args(self):
        r = self._run("scan", [])
        self.assertFalse(r["success"])

    def test_scan_invalid_ip(self):
        r = self._run("scan", ["bad.ip"])
        self.assertFalse(r["success"])

    def test_scan_valid_ip(self):
        r = self._run("scan", ["127.0.0.1"])
        self.assertTrue(r["success"])

    # --- Monitor ---
    def test_monitor(self):
        r = self._run("monitor")
        self.assertTrue(r["success"])
        self.assertIn("Monitoring", r["message"])

    # --- Unknown command ---
    def test_unknown_command(self):
        r = self._run("doesnotexist")
        self.assertFalse(r["success"])
        self.assertIn("Unknown command", r["message"])

    # --- All platforms ---
    def test_all_platforms_help(self):
        for platform in ["cli", "discord", "telegram", "slack", "web", "google_chat"]:
            r = self._run("help", platform=platform)
            self.assertTrue(r["success"], f"failed on platform {platform}")


class TestDatabase(unittest.TestCase):
    """Test DatabaseManager operations."""

    @classmethod
    def setUpClass(cls):
        cls.tmpdir = tempfile.mkdtemp(prefix="rk_db_test_")
        try:
            from red_kitsume import DatabaseManager
            cls.DatabaseManager = DatabaseManager
            cls.available = True
        except Exception:
            cls.available = False

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmpdir, ignore_errors=True)

    def setUp(self):
        if not self.available:
            self.skipTest("red_kitsume module not importable")
        self.db = self.DatabaseManager(
            db_path=os.path.join(self.tmpdir, f"test_{id(self)}.db")
        )

    def test_block_unblock(self):
        self.db.block_ip("1.1.1.1", "reason", "tester")
        self.assertTrue(self.db.is_ip_blocked("1.1.1.1"))
        self.db.unblock_ip("1.1.1.1")
        self.assertFalse(self.db.is_ip_blocked("1.1.1.1"))

    def test_alert(self):
        self.db.save_alert("test_type", "high", "1.1.1.1", "test alert")
        alerts = self.db.get_alerts()
        self.assertGreaterEqual(len(alerts), 1)

    def test_stats(self):
        stats = self.db.get_threat_statistics()
        self.assertIn("total_threats", stats)
        self.assertIn("blocked_count", stats)


class TestThreatDetection(unittest.TestCase):
    """Test ThreatDetector methods (without real packet capture)."""

    @classmethod
    def setUpClass(cls):
        cls.tmpdir = tempfile.mkdtemp(prefix="rk_td_test_")
        try:
            from red_kitsume import (Config, DatabaseManager, ThreatDetector,
                                      ThreatSeverity)
            cls.Config = Config
            cls.DatabaseManager = DatabaseManager
            cls.ThreatDetector = ThreatDetector
            cls.ThreatSeverity = ThreatSeverity
            cls.available = True
        except Exception:
            cls.available = False

    @classmethod
    def tearDownClass(cls):
        shutil.rmtree(cls.tmpdir, ignore_errors=True)

    def setUp(self):
        if not self.available:
            self.skipTest("red_kitsume module not importable")
        cfg = self.Config()
        self.db = self.DatabaseManager(
            db_path=os.path.join(self.tmpdir, f"td_{id(self)}.db")
        )
        self.td = self.ThreatDetector(cfg, self.db)

    def test_syn_flood_detection(self):
        event = self.td.detect_syn_flood("1.2.3.4", "5.6.7.8", 1000)
        self.assertIsNotNone(event)
        self.assertEqual(event.severity, self.ThreatSeverity.HIGH)

    def test_udp_flood_detection(self):
        event = self.td.detect_udp_flood("1.2.3.4", "5.6.7.8", 5000)
        self.assertIsNotNone(event)

    def test_icmp_flood_detection(self):
        event = self.td.detect_icmp_flood("1.2.3.4", "5.6.7.8", 5000)
        self.assertIsNotNone(event)

    def test_dos_detection(self):
        event = self.td.detect_dos_attack("1.2.3.4", "5.6.7.8", 10000)
        self.assertIsNotNone(event)
        self.assertEqual(event.severity, self.ThreatSeverity.CRITICAL)

    def test_no_false_positive(self):
        event = self.td.detect_syn_flood("1.2.3.4", "5.6.7.8", 1)
        self.assertIsNone(event)


def run_suite() -> int:
    print(f"\n{Colors.BOLD}{Colors.CYAN}{'='*70}")
    print(f"  RED-KITSUME-V1 - Command Test Suite")
    print(f"{'='*70}{Colors.RESET}\n")

    loader = unittest.TestLoader()
    suite = unittest.TestSuite()

    for cls in [TestCommandProcessor, TestDatabase, TestThreatDetection]:
        suite.addTests(loader.loadTestsFromTestCase(cls))

    runner = unittest.TextTestRunner(verbosity=2)
    result = runner.run(suite)

    print(f"\n{Colors.BOLD}{'─'*70}{Colors.RESET}")
    if result.wasSuccessful():
        print(f"{Colors.GREEN}{Colors.BOLD}✓ All tests passed!{Colors.RESET}")
        return 0
    else:
        print(f"{Colors.RED}{Colors.BOLD}✗ Some tests failed.{Colors.RESET}")
        return 1


if __name__ == "__main__":
    try:
        sys.exit(run_suite())
    except KeyboardInterrupt:
        print("\nInterrupted.")
        sys.exit(130)

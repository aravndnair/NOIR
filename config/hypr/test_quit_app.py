"""Run with python3 -m unittest config.hypr.test_quit_app. No live quit requests."""
import os
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

from config.hypr import quit_app as app


class QuitTests(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.logs = {
            "gameprocess": "AppID 1 adding PID 20\nRemove 1 from running list",
            "content": "AppID 1 state changed : Fully Installed,",
            "cloud": "[AppID 1] Starting sync (down,)\n[AppID 1] Successfully synced",
        }
        for name in self.logs:
            self.write_log(name)

    def write_log(self, name, extra=""):
        path = self.root / (name + "_log.txt")
        path.write_text(self.logs[name] + "\n" + extra)
        os.utime(path, (1, 1))

    def test_activity(self):
        app.check_logs(self.root)
        for name, extra in [
            ("gameprocess", "AppID 2 adding PID 5"),
            ("cloud", "[AppID 2] Starting sync (up,)\n[AppID 1] Successfully synced"),
            ("cloud", "[AppID 2] Upload failed"),
            ("content", "AppID 2 state changed : Downloading,"),
        ]:
            with self.subTest(extra=extra):
                self.write_log(name, extra)
                with self.assertRaises(ValueError):
                    app.check_logs(self.root)
                self.write_log(name)
        (self.root / "cloud_log.txt").touch()
        with self.assertRaises(ValueError):
            app.check_logs(self.root)

    def test_libraries(self):
        apps = self.root / "steamapps"
        apps.mkdir()
        (apps / "libraryfolders.vdf").write_text(f'"path" "{self.root}"')
        manifest = apps / "appmanifest_1.acf"
        idle = ('"StateFlags" "4" "BytesToDownload" "1" "BytesDownloaded" "1" '
                '"BytesToStage" "1" "BytesStaged" "1"')
        manifest.write_text(idle)
        app.check_libraries(self.root)
        for field in ("BytesDownloaded", "BytesStaged"):
            manifest.write_text(idle.replace(f'"{field}" "1"', f'"{field}" "0"'))
            with self.assertRaises(ValueError):
                app.check_libraries(self.root)
        manifest.write_text(idle)
        (apps / "downloading/2").mkdir(parents=True)
        with self.assertRaises(ValueError):
            app.check_libraries(self.root)

    @patch.object(app, "query")
    def test_guard_and_games(self, query):
        query.return_value = "active"
        with self.assertRaisesRegex(ValueError, "Evrima"):
            app.check_steam()
        query.side_effect = ["inactive", '[{"class":"steam_app_123"}]']
        with self.assertRaisesRegex(ValueError, "game window"):
            app.check_steam()

    @patch.object(app.sp, "run")
    @patch.object(app, "check_steam")
    def test_confirmation(self, check, run):
        (self.root / "steam.pid").write_text(str(os.getpid()))
        runtime = self.root / "root/steamrt64"
        runtime.mkdir(parents=True)
        (runtime / "steam").symlink_to("/proc/self/exe")
        with patch.object(app, "STEAM", self.root / "root"):
            run.return_value.returncode = 1
            app.quit_steam()
            self.assertEqual(run.call_count, 1)
            self.assertIn("--default-cancel", run.call_args.args[0])
            run.return_value.returncode = 0
            check.side_effect = [None, ValueError("busy")]
            with self.assertRaises(ValueError):
                app.quit_steam()
            self.assertEqual(run.call_count, 2)
            check.side_effect = None
            app.quit_steam()
            run.assert_called_with(["steam", "-shutdown"], check=True)

    @patch.object(app.sp, "run")
    @patch.object(app, "check_steam")
    def test_steam_already_exited(self, check, run):
        # Linux PIDs are always smaller than this value.
        (self.root / "steam.pid").write_text("99999999")
        with patch.object(app, "STEAM", self.root / "root"):
            app.quit_steam()
            self.assertFalse(app.steam_process(99999999, allow_helper=True))
            with self.assertRaises(FileNotFoundError):
                app.steam_process(os.getpid())
        check.assert_not_called()
        run.assert_not_called()

    @patch.object(app.sp, "run")
    @patch.object(app, "check_steam")
    @patch.object(app, "steam_process", side_effect=[True, False])
    def test_steam_exits_during_confirmation(self, process, check, run):
        (self.root / "steam.pid").write_text("2909")
        run.return_value.returncode = 0
        with patch.object(app, "STEAM", self.root / "root"):
            app.quit_steam()
        self.assertEqual(run.call_count, 1)
        self.assertEqual(run.call_args.args[0][0], "zenity")

    @patch.object(app.sp, "run")
    @patch.object(app, "query")
    def test_spotify(self, query, run):
        query.side_effect = ['s ":1.2"', "b false", "ok"]
        app.quit_spotify(10, "0xabc")
        run.assert_not_called()
        self.assertIn('w.pid==10 and w.address=="0xabc"', query.call_args.args[-1])
        query.side_effect = ['s ":1.2"', "b true"]
        app.quit_spotify(10, "0xabc")
        self.assertEqual(run.call_args.args[0][-1], "Quit")

    @patch.object(app.sp, "run")
    @patch.object(app, "query", return_value='{"pid":10,"address":"0xabc","class":"org.telegram.desktop"}')
    @patch.object(Path, "read_text", return_value="[Application]\nname=org.telegram.desktop")
    def test_telegram_and_focus_change(self, read, query, run):
        app.main(10, "0xdef")
        run.assert_not_called()
        app.main(10, "0xabc")
        run.assert_called_once_with(["flatpak", "run", "--command=Telegram",
                                     "org.telegram.desktop", "-quit"], check=True)

    @patch.object(app.sp, "run")
    @patch.object(app, "query")
    @patch.object(Path, "read_bytes", return_value=b"")
    def test_game_confirmation(self, read, query, run):
        for marker in ({"class": "steam_app_376210"}, {"initialClass": "TheIsleClient-Win64-Shipping.exe"},
                       {"contentType": "game"}, {"class": "native-game"}):
            read.return_value = b"SteamGameId=123" if marker.get("class") == "native-game" else b""
            window = {"class": "example", "pid": 10, "address": "0xabc", **marker}
            query.return_value = app.json.dumps(window)
            for result in (1, 5, 0):
                query.reset_mock()
                run.return_value.returncode = result
                app.main(10, "0xabc")
                self.assertIn("--default-cancel", run.call_args.args[0])
                self.assertEqual(query.call_count, 2 if result == 0 else 1)
                if result == 0:
                    self.assertIn('w.pid==10 and w.address=="0xabc"', query.call_args.args[-1])

    @patch.object(app.sp, "run")
    @patch.object(app, "query")
    @patch.object(Path, "read_bytes", return_value=b"")
    def test_ordinary_and_discord_close(self, read, query, run):
        for name in ("discord", "editor"):
            query.return_value = app.json.dumps({"class": name, "pid": 10, "address": "0xabc"})
            app.main(10, "0xabc")
            self.assertIn("hl.dsp.window.close()", query.call_args.args[-1])
            run.assert_not_called()

    @patch.object(app.time, "sleep")
    @patch.object(app.sp, "run")
    @patch.object(app, "query")
    @patch.object(Path, "exists", return_value=True)
    def test_other_window_prevents_quit(self, exists, query, run, sleep):
        for name, cls in [("telegram", "org.telegram.desktop"), ("spotify", "spotify"),
                          ("steam", "Steam")]:
            query.return_value = app.json.dumps([{"class": cls, "pid": 99}])
            app.after_close(10, name)
        run.assert_not_called()

    @patch.object(app.time, "sleep")
    @patch.object(app.sp, "run")
    @patch.object(app, "query", return_value="[]")
    @patch.object(Path, "exists", return_value=True)
    @patch.object(Path, "read_text", return_value="name=org.telegram.desktop")
    @patch.object(app, "same_instance", return_value=True)
    @patch.object(app, "bus_value")
    def test_telegram_tray_and_reopen(self, bus, same, read, exists, query, run, sleep):
        entries = [{"data": [2, {"label": {"data": "Disable notifications"}}, []]},
                   {"data": [1, {"label": {"data": "Quit Telegram"}}, []]}]
        bus.side_effect = [[":1.341/StatusNotifierItem"], "/MenuBar", [1, [0, {}, entries]]] * 2
        app.after_close(10, "telegram")
        self.assertEqual(run.call_args.args[0][-7:], ["Event", "isvu", "1", "clicked", "i", "0", "0"])
        run.reset_mock()
        query.side_effect = ["[]", '[{"pid":10,"class":"TelegramDesktop"}]']
        app.after_close(10, "telegram")
        run.assert_not_called()

    @patch.object(app.time, "sleep")
    @patch.object(app.sp, "run")
    @patch.object(app, "query", return_value="[]")
    @patch.object(Path, "exists", return_value=True)
    @patch.object(Path, "read_text", return_value="name=com.spotify.Client")
    @patch.object(app, "same_instance", side_effect=[False, True])
    @patch.object(app, "bus_value", side_effect=[[":1.12"], [":1.13"], True])
    def test_spotify_closed_instance(self, bus, same, read, exists, query, run, sleep):
        app.after_close(10, "spotify")
        run.assert_not_called()
        app.after_close(10, "spotify")
        self.assertEqual(run.call_args.args[0][-4:], [":1.13", "/org/mpris/MediaPlayer2", app.MPRIS, "Quit"])

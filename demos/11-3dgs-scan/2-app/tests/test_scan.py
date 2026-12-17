import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

spec = importlib.util.spec_from_file_location("scan", Path(__file__).parents[1] / "scan.py")
scan = importlib.util.module_from_spec(spec)
spec.loader.exec_module(scan)


def dataset(folder):
    folder.mkdir(parents=True)
    frames = []
    for i in range(2):
        image = folder / f"{i}.jpg"
        image.write_bytes(b"test image placeholder")
        frames.append({"file_path": image.name,
                       "transform_matrix": [[1, 0, 0, i], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]]})
    (folder / "transforms.json").write_text(json.dumps(
        {"fl_x": 100, "fl_y": 100, "w": 200, "h": 100, "frames": frames}))
    return folder


class ScanTest(unittest.TestCase):
    def test_registered_input_validation(self):
        with tempfile.TemporaryDirectory() as tmp:
            data = dataset(Path(tmp) / "data")
            self.assertEqual(2, scan.check_frames(data))
            (data / "1.jpg").unlink()
            with self.assertRaisesRegex(ValueError, "Missing image"):
                scan.check_frames(data)

    def test_invalid_pose_and_intrinsics_are_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            data = dataset(Path(tmp) / "data")
            file = data / "transforms.json"
            doc = json.loads(file.read_text())
            doc["frames"][0]["transform_matrix"][0][0] = float("nan")
            file.write_text(json.dumps(doc))
            with self.assertRaisesRegex(ValueError, "Non-finite"):
                scan.check_frames(data)
            doc["frames"][0]["transform_matrix"][0][0] = 1
            doc["fl_x"] = 0
            file.write_text(json.dumps(doc))
            with self.assertRaisesRegex(ValueError, "fl_x"):
                scan.check_frames(data)

    def test_dry_run_creates_no_output(self):
        with tempfile.TemporaryDirectory() as tmp:
            data = dataset(Path(tmp) / "data")
            out = Path(tmp) / "out"
            with patch.object(scan, "execute") as execute:
                scan.pipeline(data, out, dry_run=True)
                execute.assert_not_called()
            self.assertFalse(out.exists())

    def test_posed_pipeline_selects_generated_config_and_exports(self):
        with tempfile.TemporaryDirectory() as tmp:
            data = dataset(Path(tmp) / "data")
            out = Path(tmp) / "out"
            calls = []
            def fake(cmd, output, name, env):
                calls.append((name, cmd))
                if name == "train":
                    config = out / "outputs" / "actual_run" / "config.yml"
                    config.parent.mkdir(parents=True)
                    config.write_text("config")
                elif name == "exporter":
                    (out / "exports").mkdir()
                    (out / "exports" / "point_cloud.ply").write_text("ply\nend_header\n")
            with patch.object(scan, "execute", side_effect=fake):
                scan.pipeline(data, out, skip_check=True)
            self.assertEqual(["train", "exporter"], [name for name, _ in calls])
            export_args = calls[1][1]
            self.assertEqual(out / "outputs" / "actual_run" / "config.yml",
                             Path(export_args[export_args.index("--load-config") + 1]))
            self.assertEqual("done", json.loads((out / "run.json").read_text())["state"])

    def test_training_failure_stops_export_and_preserves_failure_record(self):
        with tempfile.TemporaryDirectory() as tmp:
            data = dataset(Path(tmp) / "data")
            out = Path(tmp) / "out"
            with patch.object(scan, "execute", side_effect=RuntimeError("training failed")) as execute:
                with self.assertRaisesRegex(RuntimeError, "training failed"):
                    scan.pipeline(data, out, skip_check=True)
                self.assertEqual(1, execute.call_count)
            self.assertEqual("failed", json.loads((out / "run.json").read_text())["state"])

    def test_video_stage_precedes_training(self):
        with tempfile.TemporaryDirectory() as tmp:
            source = Path(tmp) / "video.mp4"
            source.touch()
            out = Path(tmp) / "out"
            calls = []
            def fake(cmd, output, name, env):
                calls.append(name)
                if name == "process_data":
                    dataset(out / "data")
                elif name == "train":
                    raise RuntimeError("stop after preprocessing")
            with patch.object(scan, "execute", side_effect=fake):
                with self.assertRaises(RuntimeError):
                    scan.pipeline(source, out, skip_check=True)
            self.assertEqual(["process_data", "train"], calls)

    def test_existing_output_is_preserved(self):
        with tempfile.TemporaryDirectory() as tmp:
            data = dataset(Path(tmp) / "data")
            out = Path(tmp) / "out"
            out.mkdir()
            marker = out / "keep.txt"
            marker.write_text("keep")
            with self.assertRaisesRegex(ValueError, "already exists"):
                scan.pipeline(data, out, dry_run=True)
            self.assertEqual("keep", marker.read_text())


if __name__ == "__main__":
    unittest.main()

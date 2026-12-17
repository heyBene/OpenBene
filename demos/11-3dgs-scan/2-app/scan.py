"""Run existing Nerfstudio tools for video, photos or registered camera poses."""
import argparse
import importlib.util
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys


def check_frames(data):
    document = json.loads((data / "transforms.json").read_text(encoding="utf-8-sig"))
    frames = document.get("frames", [])
    if len(frames) < 2:
        raise ValueError("Need at least two registered frames")
    seen = set()
    for frame in frames:
        image = data / frame["file_path"]
        if not image.is_file():
            raise ValueError(f"Missing image: {image}")
        if image.resolve() in seen:
            raise ValueError(f"Duplicate frame: {image}")
        seen.add(image.resolve())
        matrix = frame.get("transform_matrix", [])
        if len(matrix) != 4 or any(len(row) != 4 for row in matrix):
            raise ValueError(f"Expected 4x4 pose: {image}")
        if not all(isinstance(v, (int, float)) and math.isfinite(v) for row in matrix for v in row):
            raise ValueError(f"Non-finite pose: {image}")
        if any(abs(a - b) > 1e-5 for a, b in zip(matrix[3], [0, 0, 0, 1])):
            raise ValueError(f"Invalid homogeneous pose: {image}")
        for key in ("fl_x", "fl_y", "w", "h"):
            value = frame.get(key, document.get(key))
            if not isinstance(value, (int, float)) or not math.isfinite(value) or value <= 0:
                raise ValueError(f"Missing or invalid {key}: {image}")
    return len(frames)


def environment():
    # Include the interpreter's Scripts/bin directory, even without venv activation.
    env = os.environ.copy()
    env["PATH"] = str(Path(sys.executable).parent) + os.pathsep + env.get("PATH", "")
    return env


def preflight(needs_colmap, env):
    errors = []
    report = {"python": sys.executable, "tools": {}, "packages": {}}
    for name in ("nerfstudio", "gsplat", "torch"):
        available = importlib.util.find_spec(name) is not None
        report["packages"][name] = available
        if not available:
            errors.append(f"Install {name} in this Python environment")
    prebuilt = False
    if report["packages"]["gsplat"]:
        try:
            prebuilt = importlib.util.find_spec("gsplat.csrc") is not None
        except ImportError:
            pass
    report["prebuilt_gsplat"] = prebuilt
    for tool in (["ffmpeg", "ffprobe", "colmap"] if needs_colmap else []) + ([] if prebuilt else ["ninja", "nvcc"]):
        found = shutil.which(tool, path=env["PATH"])
        report["tools"][tool] = found
        if not found:
            errors.append(f"Missing {tool} on PATH")
    if os.name == "nt" and not prebuilt:
        compiler = shutil.which("cl", path=env["PATH"])
        report["tools"]["cl"] = compiler
        if not compiler:
            errors.append("Start an x64 Visual Studio developer shell so cl.exe is on PATH")
    if report["packages"]["torch"]:
        import torch
        report["torch_version"] = torch.__version__
        report["torch_cuda"] = torch.version.cuda
        report["gpu_available"] = torch.cuda.is_available()
        if not report["gpu_available"]:
            errors.append("CUDA GPU unavailable to this PyTorch environment")
        nvcc = report["tools"].get("nvcc")
        if nvcc:
            result = subprocess.run([nvcc, "--version"], env=env, capture_output=True, text=True, check=True)
            match = re.search(r"release (\d+)\.(\d+)", result.stdout)
            if match:
                report["toolkit_cuda"] = ".".join(match.groups())
                expected = torch.version.cuda or ""
                if expected and expected.split(".")[0] != match[1]:
                    errors.append(f"CUDA Toolkit {report['toolkit_cuda']} and PyTorch CUDA {expected} have different major versions")
    report["errors"] = errors
    return report


def command(module, *args):
    return [sys.executable, "-m", "nerfstudio.scripts." + module, *map(str, args)]


def execute(cmd, output, name, env):
    print(subprocess.list2cmdline(cmd), flush=True)
    with (output / (name + ".log")).open("wb") as log:
        result = subprocess.run(cmd, env=env, stdout=log, stderr=subprocess.STDOUT)
    if result.returncode:
        raise RuntimeError(f"{name} failed ({result.returncode}). See {output / (name + '.log')}")


def pipeline(source, output, steps=7000, frames=120, dry_run=False, skip_check=False):
    source = source.resolve(strict=True)
    output = output.resolve()
    if output.exists():
        raise ValueError("Output already exists. Choose a new run directory")
    if steps < 1 or frames < 2:
        raise ValueError("Steps must be positive and target frames at least two")
    posed = source.is_dir() and (source / "transforms.json").is_file()
    if posed:
        print(f"{check_frames(source)} registered frames")
    env = environment()
    if not dry_run and not skip_check:
        report = preflight(not posed, env)
        print(json.dumps(report, indent=2))
        if report["errors"]:
            raise RuntimeError("Environment check failed. Resolve the reported dependencies first")
    if not dry_run:
        output.mkdir(parents=True, exist_ok=False)

    def run(module, *options):
        cmd = command(module, *options)
        if dry_run:
            print(subprocess.list2cmdline(cmd))
        else:
            execute(cmd, output, module, env)

    manifest = {"source": str(source), "steps": steps, "targetFrames": frames, "state": "running"}
    try:
        data = source
        if not posed:
            data = output / "data"
            if source.is_file():
                run("process_data", "video", "--data", source, "--output-dir", data,
                    "--num-frames-target", frames, "--matching-method", "sequential", "--num-downscales", 2)
            else:
                if not any(p.suffix.lower() in (".jpg", ".jpeg", ".png") for p in source.iterdir()):
                    raise ValueError("Photo directory has no JPG or PNG images")
                run("process_data", "images", "--data", source, "--output-dir", data,
                    "--matching-method", "exhaustive", "--num-downscales", 2)
            if not dry_run:
                manifest["registeredFrames"] = check_frames(data)
        run("train", "splatfacto", "--data", data, "--output-dir", output / "outputs",
            "--max-num-iterations", steps, "--pipeline.datamanager.camera-res-scale-factor", 0.5,
            "--viewer.quit-on-train-completion", "True", "--vis", "viewer")
        config = output / "outputs" / "<training-run>" / "config.yml"
        if not dry_run:
            configs = list((output / "outputs").rglob("config.yml"))
            if len(configs) != 1:
                raise RuntimeError(f"Expected one training config, found {len(configs)}")
            config = configs[0]
        run("exporter", "gaussian-splat", "--load-config", config, "--output-dir", output / "exports")
        if not dry_run and not any(p.stat().st_size > 0 for p in (output / "exports").glob("*.ply")):
            raise RuntimeError("Export produced no non-empty PLY")
        manifest["state"] = "done"
    except Exception as error:
        manifest.update(state="failed", error=str(error))
        raise
    finally:
        if not dry_run:
            (output / "run.json").write_text(json.dumps(manifest, indent=2), encoding="utf8")


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path, nargs="?")
    parser.add_argument("output", type=Path, nargs="?")
    parser.add_argument("--steps", type=int, default=7000)
    parser.add_argument("--frames", type=int, default=120)
    parser.add_argument("--dry-run", action="store_true", help="Print commands without running tools or creating output")
    parser.add_argument("--check", action="store_true", help="Report environment only")
    parser.add_argument("--validate-only", action="store_true", help="Validate a registered dataset only")
    args = parser.parse_args(argv)
    try:
        if args.check:
            posed = args.source and (args.source / "transforms.json").is_file()
            report = preflight(not posed, environment())
            print(json.dumps(report, indent=2))
            return 1 if report["errors"] else 0
        if args.source is None:
            parser.error("source is required")
        if args.validate_only:
            print(f"{check_frames(args.source.resolve(strict=True))} valid registered frames")
            return 0
        if args.output is None:
            parser.error("output is required")
        pipeline(args.source, args.output, args.steps, args.frames, args.dry_run)
        return 0
    except (ValueError, OSError, RuntimeError, KeyError, TypeError) as error:
        print(f"ERROR: {error}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())

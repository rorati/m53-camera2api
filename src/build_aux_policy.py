"""Compila o helper app_process em JAR DEX para o módulo Camera2."""
import argparse
from pathlib import Path
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parent


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination", type=Path)
    parser.add_argument("--javac", required=True, type=Path)
    parser.add_argument("--d8-jar", required=True, type=Path)
    parser.add_argument("--android-jar", required=True, type=Path)
    args = parser.parse_args()

    with TemporaryDirectory() as temp:
        staging = Path(temp)
        subprocess.run([args.javac, "--release", "8", "-encoding", "UTF-8", "-d", staging,
                        ROOT / "AuxCameraPolicy.java"], check=True)
        subprocess.run([args.javac.with_name("java"), "-cp", args.d8_jar,
                        "com.android.tools.r8.D8", "--release", "--min-api", "30",
                        "--lib", args.android_jar, "--output", staging,
                        staging / "AuxCameraPolicy.class"], check=True)
        dex = ZipInfo("classes.dex")
        dex.compress_type = ZIP_DEFLATED
        with ZipFile(args.destination, "w") as bundle:
            bundle.writestr(dex, (staging / dex.filename).read_bytes())


if __name__ == "__main__":
    main()

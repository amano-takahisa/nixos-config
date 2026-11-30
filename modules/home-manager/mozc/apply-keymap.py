import sys
from pathlib import Path
from tempfile import NamedTemporaryFile

from protocol.config_pb2 import Config


RENAMED_COMMANDS = {
    "InputModeHiragana": "CompositionModeHiragana",
    "InputModeFullKatakana": "CompositionModeFullKatakana",
    "InputModeSwitchKanaType": "CompositionModeSwitchKanaType",
}


def read_config(path):
    try:
        return path.read_bytes()
    except FileNotFoundError:
        return None


def apply_keymap(keymap_path, home_directory, config_home):
    rows = []
    for row in keymap_path.read_text(encoding="utf-8").splitlines():
        prefix, separator, command = row.rpartition("\t")
        rows.append(prefix + separator + RENAMED_COMMANDS.get(command, command))
    keymap = ("\n".join(rows) + "\n").encode("utf-8")

    # Match Mozc's preference for a legacy profile when one already exists.
    profile = home_directory / ".mozc"
    if not profile.is_dir():
        profile = config_home / "mozc"
    path = profile / "config1.db"
    previous = read_config(path)
    config = Config.FromString(previous or b"")

    if config.session_keymap == Config.CUSTOM and config.custom_keymap_table == keymap:
        return

    config.session_keymap = Config.CUSTOM
    config.custom_keymap_table = keymap
    profile.mkdir(mode=0o700, parents=True, exist_ok=True)
    with NamedTemporaryFile(dir=profile, delete=False) as output:
        temporary = Path(output.name)
        try:
            output.write(config.SerializeToString())
            output.close()
            if read_config(path) != previous:
                raise RuntimeError(f"{path} changed while applying the Mozc keymap")
            temporary.replace(path)
        finally:
            temporary.unlink(missing_ok=True)

    print("Mozc keymap updated. A running Mozc server will read it on its next start.")


if __name__ == "__main__":
    apply_keymap(*map(Path, sys.argv[1:]))

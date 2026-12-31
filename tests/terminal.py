"""Drive the real terminal UI, against only the fixtures from test.sh."""
import fcntl
import json
import os
import pty
import select
import shutil
import struct
import subprocess
import sys
import termios
import time
from pathlib import Path

ck, temp = sys.argv[1:3]
clip = Path(temp) / "clip"
assert os.environ["COPPERKEY_KEYCHAIN"] == temp + "/test.keychain-db"
assert all(shutil.which(cmd) == temp + "/bin/" + cmd for cmd in ("pbpaste", "pbcopy"))


def run(args, steps, ok=True, stdout=None):  # a step sends text, or calls a function for the text
    pid, fd = pty.fork()
    if not pid:
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", 20, 88, 0, 0))
        os.environ.update(TERM="xterm-256color", LC_ALL="en_US.UTF-8")
        if stdout:
            os.dup2(os.open(stdout, os.O_WRONLY | os.O_CREAT), 1)
        os.execv(ck, [ck, *args])
    out = b""
    ended = False
    try:
        for wait, send in [*steps, (None, b"")]:
            part = b""
            timeout = time.monotonic() + 6
            while not wait or wait not in part:
                assert select.select([fd], [], [], max(0, timeout-time.monotonic()))[0], ("timeout", args, wait)
                try:
                    text = os.read(fd, 16384)
                except OSError:
                    text = b""
                if not text:
                    assert wait is None, ("early exit", args, wait)
                    break
                part += text
            out += part
            if send:
                os.write(fd, send() if callable(send) else send)
        status = os.waitpid(pid, 0)[1]
        ended = True
        assert (status == 0) == ok, (args, status)
        for secret in [b"fixture-clipboard-", b"private-synthetic-", b"renewed-via-pipe", b"other-value"]:
            assert secret not in out, "a value reached the terminal"
    finally:
        os.close(fd)
        if not ended:
            try:
                os.kill(pid, 9)
            except ProcessLookupError:
                pass
            os.waitpid(pid, 0)


def stored(name):
    return subprocess.check_output([ck, "get", name]).strip()


if sys.argv[3:] == ["init"]:
    env = Path(temp, "ask", ".env")
    env.parent.mkdir()
    env.write_text("INIT_ASK_KEY=private-synthetic-0777\n")
    run(["init", str(env.parent)], [(b"Go ahead? [y/N]", b"\r")], ok=False)
    assert "private-synthetic" in env.read_text() and not Path(temp, "ask", ".copperkey").exists()
    run(["init", str(env.parent)], [(b"Go ahead? [y/N]", b"y\r")])
    assert "private-synthetic" not in env.read_text() and stored("INIT_ASK_KEY") == b"private-synthetic-0777"

    # A key or a .copperkey file that changes while init waits for the answer: the plaintext stays.
    def change_key():
        subprocess.run([ck, "renew", "INIT_ASK_KEY"], input=b"private-synthetic-0778", check=True, stdout=subprocess.DEVNULL)
        return b"y\r"

    def change_manifest():
        env.with_name(".copperkey").write_text("INIT_ASK_KEY=PICK_GAMMA_KEY\n")
        return b"y\r"

    env.write_text("INIT_ASK_KEY=private-synthetic-0777\n")
    run(["init", str(env.parent)], [(b"Go ahead? [y/N]", change_key)], ok=False)
    assert "private-synthetic-0777" in env.read_text()
    env.write_text("INIT_ASK_KEY=private-synthetic-0778\n")
    run(["init", str(env.parent)], [(b"Go ahead? [y/N]", change_manifest)], ok=False)
    assert "private-synthetic-0778" in env.read_text()

    def change_source():
        env.write_text("INIT_ASK_KEY=private-synthetic-0779\n")
        return b"y\r"

    env.with_name(".copperkey").unlink()
    run(["init", str(env.parent)], [(b"Go ahead? [y/N]", change_source)], ok=False)
    assert "private-synthetic-0779" in env.read_text() and not env.with_name(".copperkey").exists()
    print("ok (terminal: init asks once, Enter changes nothing)")
    sys.exit()

down = b"\x1bOB"
alpha, beta = "PICK_ALPHA_KEY", "PICK_BETA_KEY"
clip.write_text("fixture-clipboard-0049")
run(["renew", "pick_"], [(b"PICK_BETA_KEY", down+b"\r"), (b"Replace PICK_BETA_KEY", b"\r")])
assert not clip.read_bytes()
assert stored(beta) == b"fixture-clipboard-0049"
assert stored(alpha) == b"renewed-via-pipe"

clip.write_text("fixture-clipboard-0050")
run(["renew"], [(b"Renew value", b"pick_bet\r"), (b"Replace PICK_BETA_KEY", b"n\r")], ok=False)
assert stored(beta) == b"fixture-clipboard-0049" and clip.read_bytes() == b"fixture-clipboard-0050"
run(["renew"], [(b"Renew value", b"\x1b")])
assert clip.read_bytes() == b"fixture-clipboard-0050"
run(["renew"], [(b"Renew value", b"fixture-clipboard-0050"), (b"No matches", b"\x1b")])
assert stored(beta) == b"fixture-clipboard-0049"
clip.write_text("")
run([], [(b"Manage keys", b"pick_bet\r"), (b"Edit service and note", down+b"\r"),
         (b"Service [beta]", b"\r"), (b"Note [other]", b"edited in picker\r")])
item = json.loads(subprocess.check_output([ck, "ls", "pick_beta", "--json"]))[0]
assert item["note"] == "edited in picker" and item["service"] == "beta"
assert stored(beta) == b"fixture-clipboard-0049"

run(["renew", alpha], [(b"(hidden)", b"private-synthetic-0331\r"), (b"Replace PICK_ALPHA_KEY", b"y\r")])
assert stored(alpha) == b"private-synthetic-0331"
clip.write_text("fixture-clipboard-0051")
run(["renew", alpha, "--paste"], [(b"Replace PICK_ALPHA_KEY", b"y\r")], stdout=temp + "/renew.out")
assert "Replace" not in Path(temp, "renew.out").read_text()
assert stored(alpha) == b"fixture-clipboard-0051"
run(["edit"], [(b"Edit details", b"pick_alp\r"), (b"Service [alpha]", b"\r"), (b"Note [keep this]", b"\r")])
assert stored(alpha) == b"fixture-clipboard-0051"
run(["manage", "pick_bet"], [(b"Manage keys", b"\r"), (b"Edit service and note", 2*down+b"\r"),
                            (b"Rename PICK_BETA_KEY", b"PICK_GAMMA_KEY\r")])
assert stored("PICK_GAMMA_KEY") == b"fixture-clipboard-0049"
run(["manage", "pick_gam"], [(b"Manage keys", b"\r"), (b"Edit service and note", 3*down+b"\r"),
                            (b"Type the name", b"WRONG\r")], ok=False)
assert stored("PICK_GAMMA_KEY") == b"fixture-clipboard-0049"
print("ok (terminal: select, filter, cancel, edit, hidden input, rename, deletion guard)")

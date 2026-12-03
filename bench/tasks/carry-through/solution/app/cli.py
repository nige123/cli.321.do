"""python -m app.cli [--config FILE] [--timeout-ms MS] [--retries N] show"""
import argparse, sys
from . import config, client, worker


def main(argv=None, env=None):
    p = argparse.ArgumentParser(prog="app")
    p.add_argument("--config")
    p.add_argument("--timeout-ms", type=float, dest="timeout_ms")
    p.add_argument("--timeout", type=float, help="deprecated: seconds")
    p.add_argument("--retries", type=int)
    p.add_argument("command", choices=["show"])
    a = p.parse_args(argv)
    cfg = config.load(a.config, env=env, flags={"timeout_ms": a.timeout_ms, "timeout": a.timeout, "retries": a.retries})
    print("timeout_ms=%g" % cfg["timeout_ms"])
    print("retries=%d" % cfg["retries"])
    print("connect=%g" % client.connect_timeout_seconds(cfg))
    print("deadline=%g" % worker.job_deadline_seconds(cfg))
    return 0


if __name__ == "__main__":
    sys.exit(main())

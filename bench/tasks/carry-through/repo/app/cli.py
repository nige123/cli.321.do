"""python -m app.cli [--config FILE] [--timeout SECONDS] [--retries N] show"""
import argparse, sys
from . import config, client, worker


def main(argv=None, env=None):
    p = argparse.ArgumentParser(prog="app")
    p.add_argument("--config")
    p.add_argument("--timeout", type=float)
    p.add_argument("--retries", type=int)
    p.add_argument("command", choices=["show"])
    a = p.parse_args(argv)
    cfg = config.load(a.config, env=env, flags={"timeout": a.timeout, "retries": a.retries})
    print("timeout=%g" % cfg["timeout"])
    print("retries=%d" % cfg["retries"])
    print("connect=%g" % client.connect_timeout_seconds(cfg))
    print("deadline=%g" % worker.job_deadline_seconds(cfg))
    return 0


if __name__ == "__main__":
    sys.exit(main())

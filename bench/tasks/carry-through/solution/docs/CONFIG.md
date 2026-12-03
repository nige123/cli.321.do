# Configuration

| Setting | Config file | Environment | Flag | Default |
|---|---|---|---|---|
| connection timeout, milliseconds | `timeout_ms` | `APP_TIMEOUT_MS` | `--timeout-ms` | 30000 |
| retries | `retries` | `APP_RETRIES` | `--retries` | 3 |

Flags win over the environment, which wins over the config file.

`timeout`, `APP_TIMEOUT` and `--timeout`, in seconds, are deprecated and
still read. Where both forms are given at one level, the new one wins.

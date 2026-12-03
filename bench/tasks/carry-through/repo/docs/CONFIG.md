# Configuration

| Setting | Config file | Environment | Flag | Default |
|---|---|---|---|---|
| connection timeout, seconds | `timeout` | `APP_TIMEOUT` | `--timeout` | 30 |
| retries | `retries` | `APP_RETRIES` | `--retries` | 3 |

Flags win over the environment, which wins over the config file.

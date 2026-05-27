# Auth & Security — Open Items

- [x] Add Redis-backed TOTP replay guard: current in-process Map is not shared across workers; required before any cluster/multi-node deployment

# The Server runs on the host network, behind the reverse proxy of DSM

The Server listens on `http://127.0.0.1:2586` of the NAS, with `network_mode: host`, and the reverse proxy of DSM serves it over HTTPS at its domain with a publicly trusted certificate, so devices need no pin. On the host network the proxy connects from `127.0.0.1`: the Server's loopback-only setup accepts the claim through it, and once claimed, `--trusted-proxy "127.0.0.1;::1"` makes it read each caller's address from the proxy's `X-Forwarded-For`. Through a trusted proxy the setup code is refused, so the claim comes before that option.

## Considered Options

- **Bridge network, port published on `127.0.0.1`**: the Server then sees the Docker gateway, not the loopback, so it needs `--allow-insecure-http`, a fixed subnet to name the gateway as trusted proxy, and a TCP relay inside the container for the claim.
- **The Server's own certificate (`--own-certificate`) on port 2586, no proxy**: works on the LAN with a pinned address, but the claim needs the same relay, and the domain and its trusted certificate were already in place.

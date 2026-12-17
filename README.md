# PING — Windows-first network diagnostics client

PING now has a Windows desktop shell (Electron), a local-only Node service, a real network diagnostics API, process-based game detection, a local game catalog, custom game profiles, explicit launch actions, and persistent test history. It is **not yet a GearUP/ExitLag-class traffic accelerator**.

## Run on Windows

Requires Node.js 22+ (or use the packaged Windows build):

```powershell
npm ci
npm run desktop
```

Build the NSIS installer on Windows:

```powershell
npm ci
npm test
npm run dist:win
```

The installer is written to `release/PING-Setup-0.2.0.exe`. The GitHub Actions workflow `.github/workflows/windows-build.yml` builds on a Windows runner. A manual dispatch on `arena/a712b64b-ping` publishes `v0.2.0` as a GitHub Release with the installer attached, but only after the Windows build and tests pass.

For the browser preview / local diagnostics server:

```bash
npm start
```

The server binds to loopback (`127.0.0.1`) by default. **Do not expose it to a network.** The preview sandbox explicitly opts into remote API access; local process-launching remains loopback-only.

## Implemented and testable

- Five sequential ICMP echo probes per public test node when the OS `ping` utility is available; separately, five TCP handshake measurements to port 443. ICMP and TCP results are never mixed.
- Average RTT and jitter from ordered samples; ICMP non-responses / TCP connection failures are reported separately. ICMP silence can mean a firewall or destination filter, not necessarily packet loss on the game route.
- Automatic preference for reachable ICMP samples, with a clearly labelled TCP-connect fallback when ICMP is unavailable.
- Test-node comparison against Cloudflare, Google Public DNS, and Quad9. These are **public DNS test endpoints**, not owned acceleration gateways and not game servers.
- Windows process detection for the 11 built-in games in the library; adapter discovery through Windows PowerShell; portable best-effort detection on Linux/macOS.
- Add custom game profiles, optionally save an absolute executable path, and launch that exact saved executable after an explicit click. Launching is disabled when the local API is accessed remotely.
- Local measurement history (last 100 tests) and saved game profiles under `~/.ping/data.json`.
- Electron desktop window with context isolation, Node integration disabled, a loopback-only ephemeral API port, and no admin elevation.

Run tests with `npm test`. Tests exercise the API, profile persistence, local system discovery and one real network-measurement cycle.

## Explicitly not implemented

- **No traffic acceleration, smart routing, VPN/TUN tunnel, packet interception, or system route changes.** Picking a game only changes the UI profile; the app does not claim that a public DNS endpoint is a route to a game server.
- No real global server-region inventory, server load metrics, authenticated control plane, subscriptions, user accounts, or telemetry upload.
- No verified automatic game installation-path discovery: running processes are detected by process name, while game launching requires the user to add the exact executable path.
- No Windows kernel/service component or privileged driver. Nothing installs a driver or modifies system networking.

A commercial-grade accelerator still requires infrastructure and security work outside this repository: operated Linux gateways in the advertised regions, a WireGuard-compatible data plane and Windows tunnel integration, per-game traffic policy, authenticated API/key distribution, availability monitoring, abuse controls, privacy/security review, and real-world route tests. No gateways or cloud accounts were supplied, so PING does not fabricate their presence or route benefits.

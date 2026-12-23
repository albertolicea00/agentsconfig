# MikroTik hAP lite — Surfshark VPN Wi-Fi

Config applied on 2026-12-19 with Codex (session `01a28aed-679c-7cb3-93b3-6bc9e08e1deb`) and documented here from that session's log. The VPN bypass below was applied and tested on the live router on 2026-12-22.

## Device and network

| Item | Value |
|---|---|
| Model | MikroTik hAP lite (`RB941-2nD`), MIPS 650 MHz, 32 MB RAM |
| RouterOS | 6.49.17 (stable). RouterOS 7 is not recommended with 32 MB RAM |
| Admin | `http://192.168.88.1/` (WebFig), SSH on port 22, user `admin` |
| WAN | `ether1`, DHCP client from the main router (`192.168.1.0/24`, was `192.168.1.112`) |
| LAN / Wi-Fi | bridge `192.168.88.1/24`, default `defconf` setup, SSID `MikroTik-<serial>` |
| Link speed | 100 Mbps ports, 2.4 GHz Wi-Fi only (about 11 MB/s wired) |

The Mac keeps its Ethernet cable on the main router. Only clients on the MikroTik Wi-Fi go through the VPN.

## What was configured

IKEv2 with EAP-MSCHAPv2 to `us-mia.prod.surfshark.com`, following the [Surfshark MikroTik IKEv2 guide](https://support.surfshark.com/hc/en-us/articles/360012906220-MikroTik-router-tutorial-with-IKEv2). The whole `192.168.88.0/24` LAN is sent through the tunnel. Verified on 2026-12-19: a Wi-Fi client exited with a Surfshark Miami IP, and the Mac LAN kept its normal exit.

Steps, all in [`surfshark-ikev2.rsc`](surfshark-ikev2.rsc):

1. Import the Surfshark Root CA (`surfshark_ikev2.crt`).
2. Create the IPsec profile, proposal, policy group, policy template, mode-config, peer and identity, all named `Surfshark-Miami`.
3. Add address list `Surfshark-Miami-LAN` and set it as the mode-config `src-address-list`.
4. Disable the `defconf: fasttrack` filter rule. Fasttrack bypasses IPsec policies.
5. Add TCP MSS clamps to 1300 (`Surfshark-Miami-WAN-MSS` and `Surfshark-Miami-MSS`) so large TCP segments survive the tunnel overhead.

## Apply

1. Get the IKEv2 certificate from Surfshark → Manual setup → IKEv2 → Files (it needs a logged-in session). Service credentials are on the Credentials tab and differ from the account login.
2. `scp -O surfshark_ikev2.crt admin@192.168.88.1:surfshark_ikev2.crt`
3. In the router terminal (SSH or WebFig), set the credentials as globals, then import:

   ```
   :global ssUser "<service-username>"
   :global ssPass "<service-password>"
   /import file-name=surfshark-ikev2.rsc
   ```

   Upload the `.rsc` with `scp -O` first.
4. Check: `/ip ipsec active-peers print` shows `established`, and a Wi-Fi client sees a Surfshark IP.

## VPN bypass (`profiles/vpn.json`)

Destinations in `bypass-webs` leave through the normal connection (`ether1` masquerade) instead of Surfshark. `bypass-apps` is for Mac processes and is ignored here.

```
profiles/microtik/gen-vpn-bypass.sh     # vpn.json -> vpn-bypass.rsc
scp -O vpn-bypass.rsc admin@192.168.88.1:vpn-bypass.rsc
/import file-name=vpn-bypass.rsc        # on the router
```

How it works: the tunnel's dynamic `src-nat` rewrites every LAN source to the mode-config address unless the destination is in `dst-address-list=!Surfshark-Miami-LAN`. The script `vpn-bypass-sync` (scheduler, every 30 min and at startup) resolves each host and keeps the IPs in that same list with `comment=vpn-bypass`. Those flows skip the src-nat, match no encrypt policy, and use the default masquerade. Plain `action=none` IPsec policies do not work, because src-nat runs before policy matching.

Tested 2026-12-22 from a Wi-Fi client with `curl --interface en0 https://1.1.1.1/cdn-cgi/trace`: a normal destination exits with the Surfshark IP (US), and `1.1.1.1` exits with the main connection IP (CU), same as over Ethernet.

Limits:
- Matching is per IP. Ports and paths are dropped (`secure.etecsa.net:8443` bypasses the whole host IP) and subdomains need their own entry in `vpn.json`.
- The router resolves the names itself. A host that rotates IPs or answers differently to the client can leak through the tunnel until the next sync.
- First run: about 8 hosts did not resolve (`etecsa.net`, `nauta.cu`, `portal.nauta.cu`, `cuba.travel`, `gob.cu`, `gacetaoficial.gob.cu`, `sld.cu`, `ecured.cu`). The router's upstream DNS times out on some `.cu` names. They are retried each sync. Check with `/log print where message~"cannot resolve"`.
- `youtube.com` alone catches little traffic, since video comes from `googlevideo.com`.
- Remove everything: `/ip firewall address-list remove [find comment=vpn-bypass]`, `/system scheduler remove vpn-bypass-sync`, `/system script remove vpn-bypass-sync`.
- Router backup before the change: `pre-vpn-bypass.rsc` in the router's Files.

## Secrets

Real values live in `profiles/microtik/.env` (gitignored, mode 600). Copy `.env.example` to `.env` and fill it in on a new machine. Load it with `set -a; . ./.env; set +a`, then pass `$SURFSHARK_USER` and `$SURFSHARK_PASSWORD` to the router as `ssUser` and `ssPass`.

Not in git: router admin password, Wi-Fi password, Surfshark service credentials and the certificate copy. On the Mac they live in the macOS Keychain (`Surfshark MikroTik IKEv2`) and in `~/Documents/Surfshark-MikroTik/` (`.env`, `configuracion.txt`, `.crt`). The `.env` is plain text. The Surfshark credentials and the router admin password were also typed into the Codex session log under `~/.codex/sessions/`, so rotate them if that folder is ever shared or backed up.

## Known gaps

- The first MSS rules went through several edits in the session, so the live router may hold a duplicate `Surfshark-Miami-MSS` rule. The `.rsc` has the intended final state. Run `/ip firewall mangle print` to check.
- On the live router the identity references the certificate as `surfshark_ikev2.crt_0`. The `.rsc` looks the name up by common name (`Surfshark Root CA`) instead, and that lookup is untested.
- The router admin password is still the factory sticker one. Change it.
- Suggested but not applied: rename the SSID to `Surfshark-Miami`, a kill switch (block LAN forwarding to `ether1` when the tunnel is down, today clients fall back to the normal connection), DHCP reservations, and `/system backup save` plus `/export`.

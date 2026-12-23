# MikroTik hAP lite — Surfshark VPN Wi-Fi

Config applied on 2026-12-19 with Codex (session `01a28aed-679c-7cb3-93b3-6bc9e08e1deb`) and documented here from that session's log. The original host-based VPN bypass was applied and tested on the live router on 2026-12-22.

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
scp -O profiles/microtik/vpn-bypass.rsc admin@192.168.88.1:vpn-bypass.rsc
/import file-name=vpn-bypass.rsc        # on the router
```

How it works: the tunnel's dynamic `src-nat` rewrites every LAN source to the mode-config address unless the destination is in `dst-address-list=!Surfshark-Miami-LAN`. The script `vpn-bypass-sync` (scheduler, every 30 min and at startup) resolves each host and keeps the IPs in that same list with `comment=vpn-bypass`. Those flows skip the src-nat, match no encrypt policy, and use the default masquerade. Plain `action=none` IPsec policies do not work, because src-nat runs before policy matching.

Tested 2026-12-22 from a Wi-Fi client with `curl --interface en0 https://1.1.1.1/cdn-cgi/trace`: a normal destination exits with the Surfshark IP (US), and `1.1.1.1` exits with the main connection IP (CU), same as over Ethernet.

Limits:
- Matching is per IP. Ports and paths are dropped (`secure.etecsa.net:8443` bypasses the whole host IP) and subdomains need their own entry in `vpn.json` unless covered by the DNS cache scan.
- The router resolves the names itself. A host that rotates IPs or answers differently to the client can leak through the tunnel until the next sync.
- First run: about 8 hosts did not resolve (`etecsa.net`, `nauta.cu`, `portal.nauta.cu`, `cuba.travel`, `gob.cu`, `gacetaoficial.gob.cu`, `sld.cu`, `ecured.cu`). The router's upstream DNS times out on some `.cu` names. They are retried each sync. Check with `/log print where message~"cannot resolve"`.
- The host list covers `youtube.com` and `googlevideo.com`. Video servers use separate addresses. The optional scan below covers cached subdomains of `googlevideo.com`. It leaves `ytimg.com` out.
- All clients using the tunnel bypass it for any site sharing a listed IP, including unrelated sites on a shared CDN. Names without an A record (`xvideos.com` apex and `yourporn.com` during testing) add nothing.

### DNS cache scan for video servers

As of 2026-12-23, the last successful host sync installed 29 addresses. The Wi-Fi connection dropped before the DNS scan could be installed and tested. Importing the generated file above installs both jobs.

List one suffix per line in `bypass-dns-suffixes.txt`, then regenerate and import. Every minute, `vpn-bypass-dns` scans the router's cached A records for the exact domain or a subdomain. It adds missing IPs with the comment `vpn-bypass-dns` for 12 hours. A cache entry can expire before a scan, and an address can stay excluded after DNS changes. A client using encrypted DNS or a local proxy that skips the router will not populate this cache.

To test, start a video and copy a real video hostname from the browser's network panel. Replace the placeholder below and query the router from a LAN client.

```sh
dig @192.168.88.1 VIDEO_HOSTNAME A +short
```

Run these commands on the router and compare the returned IPv4 address with the list. An address already present under `vpn-bypass` will not get a second entry.

```
/system script run vpn-bypass-dns
/ip firewall address-list print where list="Surfshark-Miami-LAN"
```

### Rollback

To disable only the cache scan, clear the suffix file, regenerate and reimport. Existing temporary entries expire within 12 hours. To remove both jobs and their entries immediately, run the following on the router. The original export is `pre-vpn-bypass.rsc` in Files.

```
/system scheduler remove [find where name="vpn-bypass-dns"]
/system scheduler remove [find where name="vpn-bypass-sync"]
/system script remove [find where name="vpn-bypass-dns"]
/system script remove [find where name="vpn-bypass-sync"]
/ip firewall address-list remove [find where comment="vpn-bypass-dns"]
/ip firewall address-list remove [find where comment="vpn-bypass"]
```

### Wi-Fi and load observations (2026-12-23)

CPU readings ranged from 71% to 94% with two clients, about 60 connections and 5 MiB of 32 MiB free. SSH itself increased console load. At idle, networking, wireless and IPsec each measured at most 1.5%. No sample captured a dropout, so the cause remains unknown. The 78 logged events belonged to another client with a weak signal (−72 to −88 dBm). The Mac's signal was unavailable.

For a repeat test, compare `/tool profile` at idle and during video playback, keeping SSH polling to a minimum. Change one variable at a time. These options remain untested:

- Increase the scan interval from one to five minutes in the generator if cache scans cause spikes. Review recurring DNS timeouts before removing any host.
- Restrict VPN coverage to selected clients only if direct access is acceptable for every other device.
- For suspected radio interference, test a quiet 20 MHz channel (1, 6 or 11) with wired access available in case Wi-Fi drops.
- Changing the IPsec proposal to AES-128-CBC could interrupt the tunnel if the provider rejects it. Verify compatibility and measure IPsec load first.

## Secrets

Real values live in `profiles/microtik/.env` (gitignored, mode 600). Copy `.env.example` to `.env` and fill it in on a new machine. Load it with `set -a; . ./.env; set +a`, then pass `$SURFSHARK_USER` and `$SURFSHARK_PASSWORD` to the router as `ssUser` and `ssPass`.

Not in git: router admin password, Wi-Fi password, Surfshark service credentials and the certificate copy. On the Mac they live in the macOS Keychain (`Surfshark MikroTik IKEv2`) and in `~/Documents/Surfshark-MikroTik/` (`.env`, `configuracion.txt`, `.crt`). The `.env` is plain text. The Surfshark credentials and the router admin password were also typed into the Codex session log under `~/.codex/sessions/`, so rotate them if that folder is ever shared or backed up.

## Known gaps

- The first MSS rules went through several edits in the session, so the live router may hold a duplicate `Surfshark-Miami-MSS` rule. The `.rsc` has the intended final state. Run `/ip firewall mangle print` to check.
- On the live router the identity references the certificate as `surfshark_ikev2.crt_0`. The `.rsc` looks the name up by common name (`Surfshark Root CA`) instead, and that lookup is untested.
- The router admin password is still the factory sticker one. Change it.
- Suggested but not applied: rename the SSID to `Surfshark-Miami`, a kill switch (block LAN forwarding to `ether1` when the tunnel is down, today clients fall back to the normal connection), DHCP reservations, and `/system backup save` plus `/export`.

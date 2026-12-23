# Surfshark IKEv2 (Miami) for MikroTik hAP lite, RouterOS 6.49.17
# Source: replayed from a Codex session on 2026-12-19. No secrets in this file.
#
# Before /import, upload surfshark_ikev2.crt to the router (scp -O) and set the
# service credentials as globals in the router terminal (not stored on disk):
#   :global ssUser "<surfshark-service-username>"
#   :global ssPass "<surfshark-service-password>"
#   /import file-name=surfshark-ikev2.rsc

:global ssUser
:global ssPass
:if ([:len $ssUser] = 0 || [:len $ssPass] = 0) do={ :error "set ssUser and ssPass first" }

# Surfshark Root CA (service credentials differ from the Surfshark account login)
:if ([:len [/certificate find where common-name="Surfshark Root CA"]] = 0) do={
    /certificate import file-name=surfshark_ikev2.crt passphrase=""
}
:local caName [/certificate get [find where common-name="Surfshark Root CA"] name]

# IPsec building blocks
/ip ipsec profile add name=Surfshark-Miami
/ip ipsec proposal add name=Surfshark-Miami pfs-group=none
/ip ipsec policy group add name=Surfshark-Miami
/ip ipsec policy add dst-address=0.0.0.0/0 group=Surfshark-Miami proposal=Surfshark-Miami src-address=0.0.0.0/0 template=yes
/ip ipsec mode-config add name=Surfshark-Miami responder=no
/ip ipsec peer add name=Surfshark-Miami address=us-mia.prod.surfshark.com exchange-mode=ike2 profile=Surfshark-Miami
/ip ipsec identity add peer=Surfshark-Miami auth-method=eap eap-methods=eap-mschapv2 \
    certificate=$caName username=$ssUser password=$ssPass \
    policy-template-group=Surfshark-Miami mode-config=Surfshark-Miami generate-policy=port-strict

# Route the router LAN through the tunnel
/ip firewall address-list add address=192.168.88.0/24 list=Surfshark-Miami-LAN
/ip ipsec mode-config set [find where name=Surfshark-Miami] src-address-list=Surfshark-Miami-LAN

# Fasttrack bypasses IPsec policy matching, so it must be off for tunneled traffic
/ip firewall filter disable [find where action=fasttrack-connection and comment="defconf: fasttrack"]

# MSS clamp: IPsec overhead breaks large TCP segments otherwise
/ip firewall mangle add chain=forward src-address=192.168.88.0/24 out-interface=ether1 protocol=tcp \
    tcp-flags=syn tcp-mss=1301-65535 action=change-mss new-mss=1300 comment=Surfshark-Miami-WAN-MSS
/ip firewall mangle add chain=forward dst-address=192.168.88.0/24 ipsec-policy=in,ipsec protocol=tcp \
    tcp-flags=syn tcp-mss=1301-65535 action=change-mss new-mss=1300 comment=Surfshark-Miami-MSS

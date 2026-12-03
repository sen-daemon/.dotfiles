#!/bin/bash

function display_usage() {
	echo "Usage: $0 [vpn_ip_prefix] [client_name] [client_vpn_ip_suffix] [server_name] [server_external_address] [server_lan_prefix] [server_lan_dns_ip] [allow_client_interaction]"
	echo "Example: $0 10.100.0. laptop 2 wg0 ddns.com:51820 192.168.1. 192.168.1.2 0 (assuming server public key exists at /etc/wireguard/\$server_name.pub"
}

# usage details
if [[ ( $@ == "--help") ||  $@ == "-h" ]]; then
	display_usage
	exit 0
elif [ "$#" -ne 8 ]; then
	echo "Incorrect number of arguments"
	display_usage
	exit 0
fi 

# only grant owner permission to newly created files
umask 077

vpn_ip_prefix="$1"
client_name="$2"
client_vpn_ip="$1$3"
server_name="$4"
server_vpn_ip="${1}1"
server_external_address="$5"
server_lan_prefix="$6"
server_lan_dns_ip="$7"
allow_client_interaction="$8"

# generate client keys
client_priv_key=$(wg genkey)
client_pub_key=$(printf '%s' "$client_priv_key" | wg pubkey)
client_psk=$(wg genpsk)

# update server conf
echo "# $client_name" >> /etc/wireguard/${server_name}.conf
echo "[Peer]" >> /etc/wireguard/${server_name}.conf
echo "PublicKey = $client_pub_key" >> /etc/wireguard/${server_name}.conf
echo "PresharedKey = $client_psk" >> /etc/wireguard/${server_name}.conf
echo "AllowedIPs = $client_vpn_ip/32" >> /etc/wireguard/${server_name}.conf
echo "" >> /etc/wireguard/${server_name}.conf

# create client conf
echo "[Interface]" > "${client_name}.conf"
echo "Address = $client_vpn_ip/32" >> "${client_name}.conf"
echo "DNS = ${server_lan_dns_ip}" >> "${client_name}.conf"
echo "PrivateKey = $client_priv_key" >> "${client_name}.conf"
echo "" >> "${client_name}.conf"
echo "[Peer]" >> "${client_name}.conf"
echo "PublicKey = $(cat ${server_name}.pub)" >> "${client_name}.conf"
echo "PresharedKey = $client_psk" >> "${client_name}.conf"
echo "Endpoint = $server_external_address" >> "${client_name}.conf"

if (( allow_client_interaction)); then
	echo "AllowedIPs = ${server_vpn_ip}/32, ${server_lan_prefix}0/24" >> "${client_name}.conf" # clients can see each other
else
	echo "AllowedIPs = ${server_vpn_ip}/32" >> "${client_name}.conf" # clients isolated from one another
fi

echo "PersistentKeepalive = 25" >> "${client_name}.conf"

# Print QR code scanable by the Wireguard mobile app on screen
qrencode -t ansiutf8 < "${client_name}.conf"

# reload wg server
wg syncconf $server_name <(wg-quick strip $server_name)

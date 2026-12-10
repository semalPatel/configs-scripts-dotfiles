#!/bin/sh
set -eu

restrict_port() {
    firewall=$1
    chain=$2
    shift 2
    if ! "$firewall" -w 3 -C "$chain" "$@" -j REJECT --reject-with tcp-reset 2>/dev/null; then
        "$firewall" -w 3 -I "$chain" 1 "$@" -j REJECT --reject-with tcp-reset
    fi
}

# Match the original destination port on Docker's DNAT path.
restrict_port iptables DOCKER-USER -i eth0 ! -s 192.168.1.65/32 -p tcp -m conntrack --ctdir ORIGINAL --ctorigdstport 5000
restrict_port ip6tables DOCKER-USER -i eth0 -p tcp -m conntrack --ctdir ORIGINAL --ctorigdstport 5000

# Docker's userland proxy can also accept connections locally, including IPv6.
restrict_port iptables INPUT ! -i lo ! -s 192.168.1.65/32 -p tcp --dport 5000
restrict_port ip6tables INPUT ! -i lo -p tcp --dport 5000

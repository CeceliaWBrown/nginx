#!/bin/bash

# update resolv.conf
nameserver=$(cat /var/www/html/nameserver.txt)
if [[ -z "$nameserver" ]]; then
    nameserver="1.1.1.1"
fi
result=$(cat /etc/resolv.conf | grep $nameserver)
if [[ "$result" = "" ]]; then
  cp /etc/resolv.conf /root/resolv.conf.bak
  echo "nameserver $nameserver" > /etc/resolv.conf
  cat /root/resolv.conf.bak >> /etc/resolv.conf
fi
rm -fr /root/resolv.conf.bak

# generatevmessurl by trycloudflare domain
function generatevmessurl(){
    ps=$(cat /var/www/html/provider)
    if [[ -z "$ps" ]]; then
        ps=$1
    fi
    cat > config.json <<EOF
{
    "v": "2",
    "ps": "$ps",
    "add": "$1",
    "port": 443,
    "id": "fa67bca0-0bab-4e8f-b1bc-28c002a60e88",
    "aid": 0,
    "net": "ws",
    "type": "none",
    "host": "$1",
    "path": "/ray",
    "tls": "tls",
    "scy": "auto",
    "sni": "$1",
    "fp": "chrome"
}
EOF
    echo "vmess://$(base64 -w 0 config.json)" > $2
    rm -fr config.json
}

if [[ -f "/var/www/html/cloudflared-web.txt" ]]; then
    result=$(cat /var/www/html/cloudflared-web.txt)
    result=$(echo "$result" | grep 'https://.*\.trycloudflare\.com')
    thisDomain=$(echo "$result" | awk -F'|' '{print $2}' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//; s|^https://||')
    if [[ -f "/var/www/html/trycloudflare" ]]; then
        lastDomain=$(cat /var/www/html/trycloudflare)
    fi
    if [[ "$lastDomain" != "$thisDomain" ]]; then
        echo $thisDomain > /var/www/html/trycloudflare
        generatevmessurl $thisDomain /var/www/html/sub.txt
    fi
fi

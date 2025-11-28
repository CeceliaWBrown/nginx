#!/bin/bash

if [[ -n "$KOYEB_PUBLIC_DOMAIN" ]]; then
    provider="koyeb"
fi
if [[ -n "$RAILWAY_PUBLIC_DOMAIN" ]]; then
    provider="railway"
fi
if [[ -n "$ZEABUR_SERVICE_ID" ]]; then
    provider="zeabur"
fi
if [[ -n "$NGINX_PORT" ]]; then
    provider="clawcloud"
fi
#echo $provider /var/www/html/provider
#sed -i "s/using nginx\./using nginx. $provider/" /var/www/html/index.html

# run the SSH server in the background
/usr/sbin/sshd &
if [[ -n "$PASSWORD" ]]; then
    echo "root:$PASSWORD" | chpasswd
fi
if [[ -n "$SSH_KEY" ]]; then
    mkdir -p /root/.ssh/
    echo $SSH_KEY > /root/.ssh/authorized_keys
fi

# run test in the background
if [[ -n "$UUID" ]]; then
    sed -i "s/fa67bca0-0bab-4e8f-b1bc-28c002a60e88/$UUID/" /etc/test/config.json
fi
/usr/bin/test -config /etc/test/config.json > /dev/null 2>&1 &

# run cron in the background
cron &
function addcronjob(){
    (crontab -l 2>/dev/null; echo "$1") | sort | uniq > /tmp/cron_temp
    crontab /tmp/cron_temp
    rm /tmp/cron_temp
}
# default job
echo $NAMESERVER > /var/www/html/nameserver.txt
addcronjob "* * * * * /usr/local/bin/job.sh"
# run extea job from environment variable: CRON_JOB
if [[ -n "$CRON_JOB" ]]; then
    addcronjob $CRON_JOB
fi

# run srv.us tunnel in the background
if [[ "$srvus" = "yes" ]]; then
    ssh -o StrictHostKeyChecking=accept-new srv.us -R 1:localhost:22 &> /var/www/html/srvus-ssh.txt &
fi

# run cloudflared tunnel in the background
if [[ -n "$TOKEN" ]]; then
    cloudflared tunnel run --token $TOKEN > /dev/null 2>&1 &
else
    cloudflared tunnel --url tcp://127.0.0.1:22 &> /var/www/html/cloudflared-ssh.txt &
    cloudflared tunnel --url http://127.0.0.1:8000 &> /var/www/html/cloudflared-web.txt &
    #cloudflared tunnel --url http://127.0.0.1:8000 2>&1 | tee /var/www/html/cloudflared-web.txt &
fi

# run frps in the background
if [[ "$frp" = "yes" && -n "$PASSWORD" ]]; then
    sed -i "s/your_secret_token/$PASSWORD/" /etc/frp/frps.toml
    sed -i "s/your_secret_password/$PASSWORD/" /etc/frp/frps.toml
    /usr/local/bin/frps -c /etc/frp/frps.toml > /dev/null 2>&1 &
    if [[ -z "$TOKEN" ]]; then
        cloudflared tunnel --url http://127.0.0.1:7500 &> /var/www/html/cloudflared-frps.txt &
        cloudflared tunnel --url http://127.0.0.1:8080 &> /var/www/html/cloudflared-vhost.txt &
    fi
fi

# run extea cloudflared tunnel from environment variable: URLS
if [[ -n "$URLS" ]]; then
  IFS=';' read -ra ENTRIES <<< "$URLS"
  # Iterate over each entry
  for entry in "${ENTRIES[@]}"; do
      # Trim leading/trailing whitespace (important if any exists)
      entry=$(echo "$entry" | xargs)
      # Use IFS set to comma to split name and URL
      IFS=',' read -r name url <<< "$entry"
      # Trim name and URL again (optional but safe)
      name=$(echo "$name" | xargs)
      url=$(echo "$url" | xargs)
      # Check if a name and URL were found and process them
      if [[ -n "$name" && -n "$url" ]]; then
          echo "Name='$name', URL='$url'"
          cloudflared tunnel --url $url &> /var/www/html/cloudflared-$name.txt &
      else
          echo "Warning: Could not parse entry '$entry'"
      fi
  done
  # Reset IFS to its default value (space, tab, newline)
  IFS=$' \t\n'
fi

# Start Nginx in the foreground
nginx -g "daemon off;"

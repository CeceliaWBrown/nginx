FROM debian:bookworm-slim

# Install OpenSSH server and create the necessary directory
RUN apt-get update && apt-get install -y openssh-server \
    && mkdir -p /var/run/sshd /etc/test \
    && rm -rf /var/lib/apt/lists/*
# Generate SSH host keys (necessary for sshd to run)
RUN ssh-keygen -A
RUN ssh-keygen -t ed25519 -f /root/.ssh/id_ed25519 -N "" -q
# Optional: Disable root login with password for better security (recommended to use SSH keys)
RUN sed -i 's/#PermitRootLogin prohibit-password/PermitRootLogin yes/' /etc/ssh/sshd_config \
    && sed -i 's/#PasswordAuthentication yes/PasswordAuthentication yes/' /etc/ssh/sshd_config \
	&& sed -i 's/#ListenAddress 0.0.0.0/ListenAddress 127.0.0.1/' /etc/ssh/sshd_config

# test
WORKDIR /root
COPY test.tar.gz /root/test.tar.gz
RUN tar zxvf test.tar.gz && mv test /usr/bin/test && mv test.json /etc/test/config.json
COPY start.sh /usr/local/bin/start.sh
COPY job.sh /usr/local/bin/job.sh

# nginx and utils
RUN set -ex \
	&& apt-get update && apt-get install -y \
		bash tzdata ca-certificates openssl nginx \
		htop curl wget gnupg iputils-ping telnet dnsutils nano net-tools cron \
	&& mkdir -p /var/run/sshd \
    && rm -rf /var/lib/apt/lists/* \
	&& chmod +x /usr/local/bin/start.sh /usr/local/bin/job.sh
COPY default.conf /etc/nginx/sites-available/default
COPY index.html /var/www/html/index.html

# Install Cloudflared
RUN wget https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64 -O /usr/local/bin/cloudflared && \
    chmod +x /usr/local/bin/cloudflared

# Install Cloudflare WARP
RUN apt update && apt install -y curl gnupg lsb-release
RUN curl https://pkg.cloudflareclient.com/pubkey.gpg | gpg --yes --dearmor --output /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg
RUN echo "deb [arch=amd64 signed-by=/usr/share/keyrings/cloudflare-warp-archive-keyring.gpg] https://pkg.cloudflareclient.com/ $(lsb_release -cs) main" | tee /etc/apt/sources.list.d/cloudflare-client.list
#RUN apt update && apt install -y cloudflare-warp

# Install frps v0.65.0
RUN wget https://github.com/fatedier/frp/releases/download/v0.65.0/frp_0.65.0_linux_amd64.tar.gz && \
	tar zxvf frp_0.65.0_linux_amd64.tar.gz && \
	cp frp_0.65.0_linux_amd64/frps /usr/local/bin/frps
RUN rm -fr frp_0.65.0_linux_amd64
RUN mkdir -p /etc/frp
COPY frps.toml /etc/frp/frps.toml

# clean unused files
RUN rm -fr *.tar.gz

# VOLUME /etc/xray
ENV TZ=Asia/Shanghai
CMD [ "start.sh" ]

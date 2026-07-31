FROM alpine:3.20

ARG XRAY_VERSION=latest

# Install runtime dependencies
RUN apk add --no-cache \
    curl \
    openssl \
    unzip \
    ca-certificates \
    jq

# Download and install Xray-core
RUN set -eux; \
    if [ "$XRAY_VERSION" = "latest" ]; then \
      XRAY_VERSION=$(curl -s https://api.github.com/repos/XTLS/Xray-core/releases/latest | jq -r '.tag_name'); \
    fi; \
    echo "Installing Xray-core ${XRAY_VERSION}"; \
    curl -L -o /tmp/xray.zip \
      "https://github.com/XTLS/Xray-core/releases/download/${XRAY_VERSION}/Xray-linux-64.zip"; \
    unzip -o /tmp/xray.zip -d /usr/local/bin/; \
    chmod +x /usr/local/bin/xray; \
    rm -f /tmp/xray.zip; \
    xray version

# Create config directory
RUN mkdir -p /etc/xray

# Copy entrypoint and config template
COPY entrypoint.sh /entrypoint.sh
COPY config.template.json /etc/xray/config.template.json

RUN chmod +x /entrypoint.sh

EXPOSE 443/tcp

ENTRYPOINT ["/entrypoint.sh"]

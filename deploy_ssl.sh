#!/bin/bash

# Optional: Install nginx if missing
if ! command -v nginx &> /dev/null; then
    sudo apt update
    sudo apt install -y nginx
    sudo systemctl enable nginx
    sudo systemctl start nginx
    echo "Nginx installed and started."
else
    echo "Nginx already installed."
fi

# Deploy cert/key files (assumes files in /tmp/ssl-files/)
if [ ! -f /tmp/ssl-files/fullchain.crt ] || [ ! -f /tmp/ssl-files/dept-wildcard.eduhk.hk.key ]; then
    echo "Error: Cert/key files missing in /tmp/ssl-files/. Transfer them first."
    exit 1
fi
sudo mkdir -p /etc/nginx/ssl/dept-wildcard.eduhk
sudo mv /tmp/ssl-files/fullchain.crt /etc/nginx/ssl/dept-wildcard.eduhk/
sudo mv /tmp/ssl-files/dept-wildcard.eduhk.hk.key /etc/nginx/ssl/dept-wildcard.eduhk/
sudo chown root:root /etc/nginx/ssl/dept-wildcard.eduhk/*
sudo chmod 600 /etc/nginx/ssl/dept-wildcard.eduhk/dept-wildcard.eduhk.hk.key
sudo chmod 644 /etc/nginx/ssl/dept-wildcard.eduhk/fullchain.crt
sudo rm -rf /tmp/ssl-files
echo "SSL files deployed to /etc/nginx/ssl/dept-wildcard.eduhk/."

# Create/update config with HTTP redirect to HTTPS
CONFIG_FILE="/etc/nginx/sites-available/$(hostname)"
sudo tee $CONFIG_FILE > /dev/null << CONF
server {
    listen 80;
    server_name $(hostname);
    return 301 https://\$host\$request_uri;
}

server {
    listen 443 ssl;
    server_name $(hostname);
    ssl_certificate /etc/nginx/ssl/dept-wildcard.eduhk/fullchain.crt;
    ssl_certificate_key /etc/nginx/ssl/dept-wildcard.eduhk/dept-wildcard.eduhk.hk.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_prefer_server_ciphers on;
    ssl_ciphers HIGH:!aNULL:!MD5;
    ssl_stapling on;
    ssl_stapling_verify on;
    resolver 8.8.8.8 8.8.4.4 valid=300s;
    ssl_trusted_certificate /etc/nginx/ssl/dept-wildcard.eduhk/fullchain.crt;

    # Default site root (customize if needed)
    root /var/www/html;
    index index.html index.htm;
    location / {
        try_files \$uri \$uri/ =404;
    }
}
CONF
echo "Nginx config created/updated at $CONFIG_FILE."

# Symlink and remove default if needed
sudo ln -sf $CONFIG_FILE /etc/nginx/sites-enabled/
sudo rm -f /etc/nginx/sites-enabled/default
echo "Config symlinked to sites-enabled."

# Test and reload
if sudo nginx -t; then
    sudo systemctl reload nginx
    echo "Nginx reloaded successfully."
else
    echo "Error: Nginx config test failed. Check /var/log/nginx/error.log."
    exit 1
fi

echo "Deployment complete on $(hostname)."

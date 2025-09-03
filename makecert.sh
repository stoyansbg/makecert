#!/bin/bash
set -euo pipefail

show_help() {
cat <<'EOF'
==============================================
 Certificate Generation Script - Help
==============================================

This script generates private keys and X.509 certificates
using OpenSSL. Certificates are signed by a local Certificate
Authority (CA). If no CA key/certificate exists in the current
directory, the script will create one automatically.

----------------------------------------------
 Usage
----------------------------------------------
  ./makecert.sh <common_name> <config_file>

  Arguments:
    <common_name>   - The Common Name (CN) for the certificate.
                      This also determines the output file names.
                      Example: "client1" or "server"

    <config_file>   - Path to a shell-style configuration file
                      that defines certificate subject attributes.

----------------------------------------------
 Output
----------------------------------------------
  Private Key:
    <CN>.key

  Certificate:
    - If CN is "server": server.pem
    - Otherwise: <CN>-<YEAR>.pem

  Certificate Authority files (created if missing):
    cakey.pem   - Encrypted CA private key
    cacert.pem  - CA self-signed certificate
    .ca_pass    - File containing the CA key passphrase

  Temporary CSR files are automatically removed after use.

----------------------------------------------
 Config File Format
----------------------------------------------
The configuration file must be a shell-compatible file that
defines environment variables corresponding to certificate
fields. Example:

  C="US"
  ST="California"
  L="San Francisco"
  O="Example Corp"
  OU="IT Department"
  EMAIL="admin@example.com"

Notes:
  - The CN (Common Name) is taken from the first script argument,
    not from the config file.
  - All fields are optional. If not set, they will be omitted.
  - EMAIL is optional. If provided, it is added to the subject.
  - Wrap values containing spaces in quotes ("...").

----------------------------------------------
 Examples
----------------------------------------------

  # Generate a client certificate
  ./makecert.sh client1 client1.conf
  -> client1.key
  -> client1-2025.pem

  # Generate a server certificate (special case, no year in filename)
  ./makecert.sh server server.conf
  -> server.key
  -> server.pem

----------------------------------------------
 Security Notes
----------------------------------------------
- The CA private key (cakey.pem) is encrypted using the passphrase
  stored in .ca_pass. Protect this file carefully.
- The generated entity keys (client/server) are NOT encrypted
  (no passphrase) to ease use in services.
- By default, CA certificates last 10 years (3650 days).
  Generated entity certificates last 1 year (365 days).
EOF
}

# Handle help flag
if [[ $# -eq 1 && ( "$1" = "-h" || "$1" = "--help" ) ]]; then
  show_help
  exit 0
fi

if [ $# -ne 2 ]; then
  echo "Usage: $0 <common_name> <config_file>"
  echo "Try '$0 --help' for more information."
  exit 1
fi

CN="$1"
CONF_FILE="$2"
YEAR=$(date +%Y)

KEY_FILE="${CN}.key"
CSR_FILE="${CN}.csr"

CA_KEY="cakey.pem"
CA_CERT="cacert.pem"
CA_PASS=".ca_pass"

# Special case: server CN gets no year in cert filename
if [ "$CN" = "server" ]; then
  CERT_FILE="${CN}.pem"
else
  CERT_FILE="${CN}-${YEAR}.pem"
fi

# Check required config file
if [ ! -f "$CONF_FILE" ]; then
  echo "Configuration file $CONF_FILE not found!"
  exit 1
fi

# Load subject variables from config file
# Expected variables: C, ST, L, O, OU, EMAIL
source "$CONF_FILE"

# Construct subject string
make_subj() {
  local cn="$1"
  local subj="/C=${C:-}/ST=${ST:-}/L=${L:-}/O=${O:-}/OU=${OU:-}/CN=${cn}"
  if [ -n "${EMAIL:-}" ]; then
    subj="${subj}/emailAddress=${EMAIL}"
  fi
  echo "$subj"
}

# If CA cert/key is missing, create them
if [ ! -f "$CA_KEY" ] || [ ! -f "$CA_CERT" ]; then
  echo ">>> No CA key/cert found, generating new CA..."
  
  # Ensure a CA passphrase file exists
  if [ ! -f "$CA_PASS" ]; then
    echo ">>> No $CA_PASS file found, generating one..."
    openssl rand -base64 32 > "$CA_PASS"
  fi

  echo ">>> Generating CA private key..."
  openssl genrsa -aes256 -passout file:"$CA_PASS" -out "$CA_KEY" 4096

  echo ">>> Creating self-signed CA certificate..."
  CA_SUBJ=$(make_subj "My Test CA")
  openssl req -x509 -new -key "$CA_KEY" -passin file:"$CA_PASS" \
    -out "$CA_CERT" -days 3650 -subj "$CA_SUBJ" -sha256
fi

# Generate private key for CN if it doesn't exist
if [ -f "$KEY_FILE" ]; then
  echo ">>> Key file $KEY_FILE already exists, reusing it."
else
  echo ">>> Generating new private key for $CN..."
  openssl genrsa -out "$KEY_FILE" 2048
fi

echo ">>> Creating CSR for $CN..."
SUBJ=$(make_subj "$CN")
openssl req -new -key "$KEY_FILE" -out "$CSR_FILE" -subj "$SUBJ"

echo ">>> Signing certificate with CA..."
openssl x509 -req -in "$CSR_FILE" \
  -CA "$CA_CERT" -CAkey "$CA_KEY" -CAcreateserial \
  -passin file:"$CA_PASS" \
  -out "$CERT_FILE" -days 365 -sha256

echo ">>> Cleaning up CSR..."
rm -f "$CSR_FILE"

echo ">>> Done!"
echo "Generated files:"
echo "  Private Key: $KEY_FILE"
echo "  Certificate: $CERT_FILE"
echo "  CA Certificate: $CA_CERT"
echo "  CA Key: $CA_KEY (encrypted with passphrase from $CA_PASS)"


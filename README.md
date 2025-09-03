# Overview
Generic certificate chain generator.  Example use is for as an easy alternative to generating CA, client, and server certificates for Ubiquiti’s Edge Router OpenVPN server and clients.

# TL;DR:
From an SSH session into Edge Router:
```bash
sudo su -
cd /config/auth
```
## Server
```bash
./makecert.sh server certconfig.txt
reset openvpn interface vtun0
```
## Client
```bash
./makecert.sh client1 certconfig.txt
```
# Further details:
```bash
./makecert.sh --help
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
  ```


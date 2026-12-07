#!/usr/bin/env python3
"""
FishEyeVideo Square — Server HTTPS locale per test live su smartphone Android via Wi-Fi.
Genera automaticamente un certificato TLS self-signed con SAN sull'IP LAN del PC così
Chrome Android consente l'accesso alla fotocamera reale (getUserMedia).

Uso:
    python preview_web/serve_android.py
"""

import datetime
import ipaddress
import os
import socket
import ssl
import sys
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent
CERT_DIR = BASE_DIR / ".cert"
CERT_FILE = CERT_DIR / "cert.pem"
KEY_FILE = CERT_DIR / "key.pem"
PORT = int(os.environ.get("FISHEYE_PORT", "8443"))


def detect_lan_ip() -> str:
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("8.8.8.8", 80))
            return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"


def ensure_self_signed_cert(lan_ip: str) -> None:
    CERT_DIR.mkdir(parents=True, exist_ok=True)
    ip_marker = CERT_DIR / "lan_ip.txt"
    if CERT_FILE.exists() and KEY_FILE.exists() and ip_marker.exists():
        if ip_marker.read_text(encoding="utf-8").strip() == lan_ip:
            return

    from cryptography import x509
    from cryptography.hazmat.primitives import hashes, serialization
    from cryptography.hazmat.primitives.asymmetric import rsa
    from cryptography.x509.oid import NameOID

    key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
    subject = issuer = x509.Name([
        x509.NameAttribute(NameOID.COMMON_NAME, "FishEyeVideo Square Local Preview"),
    ])

    san_entries = [
        x509.DNSName("localhost"),
        x509.IPAddress(ipaddress.ip_address("127.0.0.1")),
    ]
    if lan_ip != "127.0.0.1":
        try:
            san_entries.append(x509.IPAddress(ipaddress.ip_address(lan_ip)))
        except ValueError:
            pass

    now = datetime.datetime.now(datetime.timezone.utc)
    cert = (
        x509.CertificateBuilder()
        .subject_name(subject)
        .issuer_name(issuer)
        .public_key(key.public_key())
        .serial_number(x509.random_serial_number())
        .not_valid_before(now - datetime.timedelta(days=1))
        .not_valid_after(now + datetime.timedelta(days=365))
        .add_extension(x509.SubjectAlternativeName(san_entries), critical=False)
        .sign(key, hashes.SHA256())
    )

    KEY_FILE.write_bytes(
        key.private_bytes(
            encoding=serialization.Encoding.PEM,
            format=serialization.PrivateFormat.TraditionalOpenSSL,
            encryption_algorithm=serialization.NoEncryption(),
        )
    )
    CERT_FILE.write_bytes(cert.public_bytes(serialization.Encoding.PEM))
    ip_marker.write_text(lan_ip, encoding="utf-8")


class PreviewRequestHandler(SimpleHTTPRequestHandler):
    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        ".js": "application/javascript; charset=utf-8",
        ".mjs": "application/javascript; charset=utf-8",
        ".css": "text/css; charset=utf-8",
        ".html": "text/html; charset=utf-8",
        ".png": "image/png",
        ".svg": "image/svg+xml",
    }

    def end_headers(self):
        # Evita caching stantio durante i test su Chrome Android
        self.send_header("Cache-Control", "no-store")
        super().end_headers()


def main():
    use_http = "--http" in sys.argv
    port = int(os.environ.get("FISHEYE_PORT", "8080" if use_http else "8443"))
    lan_ip = detect_lan_ip()

    handler = partial(PreviewRequestHandler, directory=str(BASE_DIR))
    httpd = ThreadingHTTPServer(("0.0.0.0", port), handler)

    if use_http:
        print("=" * 64)
        print("  FishEyeVideo Square — Local HTTP Server (per Tunnel HTTPS / USB)")
        print("=" * 64)
        print(f"  Server locale attivo su: http://localhost:{port}")
        print("-" * 64)
        print("  In una SECONDA finestra PowerShell avvia il tunnel HTTPS gratuito:")
        print(f"    ssh -R 80:localhost:{port} nokey@localhost.run")
        print("  Poi apri sul tuo Android il link https://xxxx.lhr.life stampato!")
        print("  (Zero problemi Firewall, zero avvisi certificato, funziona anche in 4G/5G)")
        print("  Premi Ctrl+C per fermare il server.")
        print("=" * 64)
    else:
        ensure_self_signed_cert(lan_ip)
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(certfile=str(CERT_FILE), keyfile=str(KEY_FILE))
        httpd.socket = context.wrap_socket(httpd.socket, server_side=True)

        print("=" * 64)
        print("  FishEyeVideo Square — Android Live Preview Server (HTTPS)")
        print("=" * 64)
        print(f"  Sul PC:       https://localhost:{port}")
        print(f"  Su Android:   https://{lan_ip}:{port}")
        print("-" * 64)
        print("  1) Assicurati di scrivere https:// (con la 's') su Chrome Android.")
        print(f"  2) Apri: https://{lan_ip}:{port}")
        print("  3) Tocca 'Avanzate' -> 'Procedi' (certificato locale self-signed).")
        print("  4) Se va in timeout, apri la porta 8443 su Windows Firewall oppure")
        print("     usa: python preview_web/serve_android.py --http + tunnel SSH.")
        print("  Premi Ctrl+C per fermare il server.")
        print("=" * 64)
    sys.stdout.flush()

    try:
        httpd.serve_forever()
    except KeyboardInterrupt:
        print("\nServer fermato.")
    finally:
        httpd.server_close()


if __name__ == "__main__":
    main()

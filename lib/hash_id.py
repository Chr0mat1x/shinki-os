#!/usr/bin/env python3
"""SHINKI OS — быстрое определение типа хеша по длине/формату."""
import re
import sys


def identify(value):
    value = value.strip()
    if not value:
        return ["пусто"]
    if re.fullmatch(r"\$2[aby]?\$\d\d?\$[./A-Za-z0-9]{53}", value):
        return ["bcrypt ($2*$)"]
    if re.fullmatch(r"\$1\$[./A-Za-z0-9]{8}\$[./A-Za-z0-9]{22}", value):
        return ["md5crypt (Unix, $1$)"]
    if re.fullmatch(r"\$5\$(rounds=\d+\$)?[./A-Za-z0-9]{16}\$[./A-Za-z0-9]{43}", value):
        return ["sha256crypt (Unix, $5$)"]
    if re.fullmatch(r"\$6\$(rounds=\d+\$)?[./A-Za-z0-9]{16}\$[./A-Za-z0-9]{86}", value):
        return ["sha512crypt (Unix, $6$)"]
    if re.fullmatch(r"\$apr1\$[./A-Za-z0-9]{8}\$[./A-Za-z0-9]{22}", value):
        return ["Apache MD5 ($apr1$)"]
    if re.fullmatch(r"\$P\$.{31}", value) or re.fullmatch(r"\$H\$.{31}", value):
        return ["phpass (WordPress/Drupal, $P$/ $H$)"]
    if re.fullmatch(r"\$s\$[./A-Za-z0-9]+", value):
        return ["sha512crypt-uj / polarbear ($s$)"]
    if re.fullmatch(r"\$dcc2?\$[./A-Za-z0-9]+", value):
        return ["Domain Cached Credentials ($DCC$)"]
    if re.fullmatch(r"[0-9a-fA-F]{32}", value):
        return ["MD5", "NTLM"]
    if re.fullmatch(r"[0-9a-fA-F]{40}", value):
        return ["SHA1", "MySQL5", "Oracle 11g"]
    if re.fullmatch(r"[0-9a-fA-F]{56}", value):
        return ["SHA224", "SHA3-224"]
    if re.fullmatch(r"[0-9a-fA-F]{64}", value):
        return ["SHA256", "SHA3-256", "RipeMD-256"]
    if re.fullmatch(r"[0-9a-fA-F]{96}", value):
        return ["SHA384", "SHA3-384"]
    if re.fullmatch(r"[0-9a-fA-F]{128}", value):
        return ["SHA512", "SHA3-512", "Whirlpool"]
    if re.fullmatch(r"[0-9a-fA-F]{16}", value):
        return ["MySQL323", "Half-MD5"]
    if re.fullmatch(r"[A-Za-z0-9+/]{16}==?", value):
        return ["Base64 (возможно, обёрнутый хеш)"]
    if re.fullmatch(r"\{SHA\}[A-Za-z0-9+/=]{28}", value):
        return ["LDAP SHA1 ({SHA})"]
    if re.fullmatch(r"\{SSHA\}[A-Za-z0-9+/=]{32}", value):
        return ["LDAP SSHA1 ({SSHA})"]
    return ["не определён"]


def main():
    arg = sys.argv[1] if len(sys.argv) > 1 else ""
    if arg:
        print("  " + ", ".join(identify(arg)))
        return
    for line in sys.stdin:
        line = line.strip()
        if not line:
            continue
        print(f"  {line[:48]:<50} -> {', '.join(identify(line))}")


if __name__ == "__main__":
    main()
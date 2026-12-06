#!/usr/bin/env bash
#
# Valida que una clave privada sirva para la firma automática de Codemagic
# (app-store-connect fetch-signing-files --create).
#
# Uso:
#   tools/validar_clave_firma.sh ../ios_distribution_private_key
#   CERTIFICATE_PRIVATE_KEY="$(cat clave.pem)" tools/validar_clave_firma.sh
#
# Sale con 0 si la clave es una RSA en PEM válida; 1 en caso contrario,
# explicando el motivo concreto.
#
set -uo pipefail

ruta="${1:-}"
if [ -n "$ruta" ]; then
  if [ ! -f "$ruta" ]; then
    echo "ERROR: no existe el archivo $ruta" >&2
    exit 1
  fi
  key="$(cat "$ruta")"
else
  key="${CERTIFICATE_PRIVATE_KEY:-}"
fi

if [ -z "$key" ]; then
  echo "ERROR: no hay clave. Pasa una ruta o define CERTIFICATE_PRIVATE_KEY." >&2
  exit 1
fi

echo "Longitud: ${#key} caracteres"

first="$(printf '%s' "$key" | head -1 | tr -d '\r')"
echo "Primera linea: $first"

case "$first" in
  "-----BEGIN RSA PRIVATE KEY-----")     fmt="RSA (PKCS#1)" ;;
  "-----BEGIN PRIVATE KEY-----")         fmt="PKCS#8" ;;
  "-----BEGIN OPENSSH PRIVATE KEY-----") fmt="OpenSSH" ;;
  "-----BEGIN EC PRIVATE KEY-----")      fmt="EC (PEM)" ;;
  *)                                     fmt="desconocido" ;;
esac
echo "Formato detectado: $fmt"

case "$fmt" in
  OpenSSH)
    echo "ERROR: es una clave OpenSSH; Codemagic necesita PEM." >&2
    echo "Generala con:" >&2
    echo "  ssh-keygen -t rsa -b 2048 -m PEM -f ~/Desktop/ios_distribution_private_key -q -N \"\"" >&2
    exit 1
    ;;
  EC*)
    echo "ERROR: es una clave EC/ECDSA; Codemagic necesita RSA." >&2
    echo "Suele ser el .p8 de App Store Connect, que no sirve para firmar." >&2
    exit 1
    ;;
  desconocido)
    if printf '%s' "$key" | head -c 200 | grep -q "PRIVATE KEY-----"; then
      echo "ERROR: la clave se pego sin saltos de linea (todo en una linea)." >&2
      echo "Debe conservar el formato multilinea del archivo .pem." >&2
    else
      echo "ERROR: el valor no contiene una cabecera PEM." >&2
      echo "Pega el archivo completo, incluidas las lineas BEGIN y END." >&2
    fi
    exit 1
    ;;
esac

lineas="$(printf '%s' "$key" | awk 'END{print NR}')"
echo "Lineas: $lineas"
if [ "$lineas" -lt 5 ]; then
  echo "ERROR: la clave esta incompleta (se esperan ~28 lineas)." >&2
  exit 1
fi

if [ "$fmt" = "RSA (PKCS#1)" ] && ! printf '%s' "$key" | tail -1 | grep -q "END RSA PRIVATE KEY"; then
  echo "ERROR: falta la linea final -----END RSA PRIVATE KEY-----." >&2
  exit 1
fi

if command -v openssl >/dev/null 2>&1; then
  info="$(printf '%s\n' "$key" | openssl pkey -noout -text 2>/dev/null || true)"
  if [ -z "$info" ]; then
    echo "ERROR: openssl no pudo leer la clave (truncada o corrupta)." >&2
    exit 1
  fi
  if printf '%s' "$info" | grep -q "ASN1 OID"; then
    echo "ERROR: openssl la identifica como EC/ECDSA; se necesita RSA." >&2
    exit 1
  fi
  echo "openssl valida la clave como RSA."
fi

echo "Clave privada correcta."

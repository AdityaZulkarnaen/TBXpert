#!/usr/bin/env bash
# Membuat .env dari .env.example bila belum ada.
# Flutter membundel .env sebagai asset, jadi file ini wajib ada saat build atau test.
# .env tidak di-commit (ada di .gitignore); skrip ini hanya menyalin contoh kosong.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ -f .env ]; then
  echo ".env sudah ada, tidak diubah."
else
  cp .env.example .env
  echo ".env dibuat dari .env.example. Isi GEMINI_API_KEY bila ingin memakai fitur konsultasi."
fi

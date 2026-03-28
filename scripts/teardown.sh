#!/bin/bash
set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m'

echo -e "${RED}Isso vai remover o container e todos os dados do SQL Server.${NC}"
read -p "Tem certeza? (s/N): " confirm

if [[ "$confirm" =~ ^[sS]$ ]]; then
  docker compose down -v
  echo -e "${GREEN}[✓]${NC} Container e volumes removidos."
else
  echo "Cancelado."
fi

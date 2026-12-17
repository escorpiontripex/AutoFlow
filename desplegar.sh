#!/usr/bin/env bash
# desplegar.sh - Despliegue de la infraestructura AutoFlow
set -euo pipefail

BASE="/opt/autoflow"
TF="$BASE/terraform"
CLAVE="/root/.ssh/autoflow_nodo"
PLAN="${1:-}"

VERDE='\033[0;32m'; ROJO='\033[0;31m'; AZUL='\033[0;34m'; FIN='\033[0m'
paso()  { echo -e "\n${AZUL}==> $1${FIN}"; }
ok()    { echo -e "${VERDE}    OK: $1${FIN}"; }
fallo() { echo -e "${ROJO}    ERROR: $1${FIN}" >&2; exit 1; }

if [[ "$PLAN" != "basico" && "$PLAN" != "completo" ]]; then
  echo "Uso: $0 {basico|completo}"
  echo "  basico   = solo el servidor web"
  echo "  completo = servidor web y base de datos"
  exit 1
fi

paso "Comprobando requisitos"
for p in terraform ansible-playbook ssh-keyscan curl; do
  command -v "$p" >/dev/null || fallo "no esta instalado: $p"
done
[[ -f "$TF/terraform.tfvars" ]] || fallo "falta $TF/terraform.tfvars"
[[ -f "$BASE/secretos.yml" ]]   || fallo "falta $BASE/secretos.yml"
[[ -f "$CLAVE" ]]               || fallo "falta la clave $CLAVE"
ok "herramientas y credenciales presentes"

paso "Creando la infraestructura con Terraform (plan: $PLAN)"
cd "$TF"
terraform init -input=false >/dev/null
terraform apply -auto-approve -input=false -var="plan=$PLAN"
ok "servidores creados"

if [[ "$PLAN" == "completo" ]]; then
  SERVIDORES="10.10.10.10 10.10.10.20"
  LIMITE=""
else
  SERVIDORES="10.10.10.10"
  LIMITE="--limit web,control"
fi

paso "Esperando a que los servidores acepten SSH"
for ip in $SERVIDORES; do
  listo=no
  for i in $(seq 1 30); do
    if ssh-keyscan -T 2 "$ip" 2>/dev/null | grep -q ssh; then listo=si; break; fi
    sleep 2
  done
  [[ "$listo" == "si" ]] || fallo "$ip no responde por SSH"
  ssh-keygen -R "$ip" -f /root/.ssh/known_hosts >/dev/null 2>&1 || true
  ssh-keyscan -H "$ip" >> /root/.ssh/known_hosts 2>/dev/null
  ok "$ip accesible"
done

cd "$BASE"
for obra in seguridad servicios monitorizacion copias; do
  paso "Aplicando la configuracion: $obra"
  ansible-playbook "playbooks/$obra.yml" $LIMITE
  ok "$obra aplicado"
done

paso "Comprobaciones finales"
codigo=$(curl -sk -o /dev/null -w '%{http_code}' --max-time 10 https://10.10.10.10 || echo 000)
[[ "$codigo" == "200" ]] && ok "web01 responde por HTTPS" || fallo "web01 devolvio $codigo"

codigo=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 http://10.10.10.5:3000/login || echo 000)
[[ "$codigo" == "200" ]] && ok "Grafana responde" || fallo "Grafana devolvio $codigo"

if [[ "$PLAN" == "completo" ]]; then
  PASS=$(grep bd_password "$BASE/secretos.yml" | cut -d'"' -f2)
  if ssh -i "$CLAVE" -o BatchMode=yes root@10.10.10.10 \
      "PGPASSWORD='$PASS' psql -h 10.10.10.20 -U autoflow_app -d autoflow -c 'SELECT 1' >/dev/null 2>&1"; then
    ok "web01 conecta con la base de datos"
  else
    fallo "web01 no conecta con la base de datos"
  fi
fi

paso "Despliegue terminado"
echo "  Plan desplegado:  $PLAN"
echo "  Web del cliente:  https://10.10.10.10"
echo "  Monitorizacion:   http://10.10.10.5:3000"

#!/bin/bash
# Prova que a copia abre e restaura: sobe um Postgres do Supabase descartavel no Docker
# (container coral-restauro), restaura nele com restaurar.sh e mostra as contagens.
# Nao usa cliente Postgres da maquina: pg_restore e psql rodam dentro do container.
# Uso: BACKUP_SENHA=... bash .github/backup/testar-restauracao.sh banco-*.dump.gpg
# Com MANTER=1 o container fica de pe para voce olhar; sem, e apagado no fim.
set -euo pipefail
arquivo=${1:?arquivo .dump.gpg}
dir=$(cd "$(dirname "$0")" && pwd)
nome=coral-restauro
imagem=public.ecr.aws/supabase/postgres:17.6.1.171
tmp=$(mktemp -d)
limpar() { rm -rf "$tmp"; [ "${MANTER:-}" = 1 ] || docker rm -f "$nome" > /dev/null 2>&1 || true; }
trap limpar EXIT

docker rm -f "$nome" > /dev/null 2>&1 || true
docker run -d --name "$nome" -e POSTGRES_PASSWORD=postgres "$imagem" > /dev/null
for _ in $(seq 60); do docker exec "$nome" pg_isready -U postgres -h localhost > /dev/null 2>&1 && break; sleep 2; done
sleep 4

# pg_restore e psql "da maquina" passam a ser os do container
mkdir "$tmp/bin"
cat > "$tmp/bin/psql" <<EOS
#!/bin/bash
exec docker exec -i $nome psql "\$@"
EOS
cat > "$tmp/bin/pg_restore" <<EOS
#!/bin/bash
# os arquivos de entrada (ultimo argumento e a lista de --use-list) vao para dentro do container
args=()
while [ \$# -gt 0 ]; do
  case "\$1" in
    --use-list) docker cp "\$2" $nome:/tmp/lista.txt > /dev/null; args+=(--use-list /tmp/lista.txt); shift 2;;
    --list) args+=(--list); shift;;
    *) args+=("\$1"); shift;;
  esac
done
n=\${#args[@]}
docker cp "\${args[\$((n-1))]}" $nome:/tmp/r.dump > /dev/null
args[\$((n-1))]=/tmp/r.dump
exec docker exec -i -e PGOPTIONS $nome pg_restore "\${args[@]}"
EOS
chmod +x "$tmp/bin/"*

# Num projeto Supabase novo as tabelas de auth e storage ja existem (o Supabase as cria).
# Aqui o container traz uma versao antiga delas, entao a estrutura vem da propria copia.
bash "$dir/decifrar.sh" "$arquivo" > "$tmp/r.dump"
docker cp "$tmp/r.dump" "$nome:/tmp/r.dump" > /dev/null
docker exec "$nome" pg_restore --list /tmp/r.dump | grep -v ' POLICY ' > "$tmp/lista.txt"
docker cp "$tmp/lista.txt" "$nome:/tmp/lista.txt" > /dev/null
docker exec "$nome" pg_restore -U supabase_admin -d postgres --schema-only --clean --if-exists --no-owner \
  -n auth -n storage -L /tmp/lista.txt /tmp/r.dump > /dev/null 2>&1

PATH="$tmp/bin:$PATH" bash "$dir/restaurar.sh" "$arquivo" "postgresql://supabase_admin:postgres@localhost:5432/postgres"

docker exec -i "$nome" psql -U supabase_admin -d postgres -tA -F' ' <<'EOS'
select format('select %L as t, count(*) as n from %I.%I', schemaname||'.'||tablename, schemaname, tablename)
from pg_tables where schemaname in ('public','auth','storage') order by 1
\gexec
EOS

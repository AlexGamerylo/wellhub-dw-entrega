-- Esquema y extensiones

CREATE SCHEMA IF NOT EXISTS wellhub;

-- para el EXCLUDE de plan_sede
CREATE EXTENSION IF NOT EXISTS btree_gist;

-- cifrado y hashes
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- para ver las consultas lentas
CREATE EXTENSION IF NOT EXISTS pg_stat_statements;

SET search_path TO wellhub, public;

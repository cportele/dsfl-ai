-- Creates or updates the role 'ldproxy' that ldproxy uses to access the database. The role can only
-- read the tables of the APIs: it owns nothing, cannot create or change tables and has no access to
-- the file system or programs of the server.
--
-- restore.sh runs this script on the first start. For a database that already exists, run it once as
-- the database owner (a superuser), see README.md. It can be repeated, e.g. to change the password.
--
-- The password is taken from the environment variable LDPROXY_DB_PASSWORD of psql or from
-- psql -v ldproxy_password=...
\set ON_ERROR_STOP on
\getenv ldproxy_password LDPROXY_DB_PASSWORD
\if :{?ldproxy_password}
\else
  DO $$ BEGIN RAISE EXCEPTION 'no password for the role ldproxy: set LDPROXY_DB_PASSWORD'; END $$;
\endif

BEGIN;

SELECT NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ldproxy') AS create_role \gset
\if :create_role
  CREATE ROLE ldproxy;
\endif
-- the connection limit leaves connections for administration (max_connections is 100)
ALTER ROLE ldproxy LOGIN PASSWORD :'ldproxy_password'
  NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION NOBYPASSRLS CONNECTION LIMIT 90;
-- the role cannot raise this limit itself
ALTER ROLE ldproxy SET temp_file_limit = '10GB';

-- no temporary tables and no connections for other roles
REVOKE ALL ON DATABASE :"DBNAME" FROM PUBLIC;
GRANT CONNECT ON DATABASE :"DBNAME" TO ldproxy;

REVOKE ALL ON SCHEMA bag, bgt, cbs FROM ldproxy;
REVOKE ALL ON ALL TABLES IN SCHEMA bag, bgt, cbs FROM ldproxy;
GRANT USAGE ON SCHEMA bag, bgt, cbs TO ldproxy;
GRANT SELECT ON ALL TABLES IN SCHEMA bag, bgt, cbs TO ldproxy;
-- also for tables that the current role creates later
ALTER DEFAULT PRIVILEGES IN SCHEMA bag, bgt, cbs GRANT SELECT ON TABLES TO ldproxy;

-- by default every role can store large objects in the database
REVOKE EXECUTE ON FUNCTION lo_creat(integer), lo_create(oid), lo_from_bytea(oid, bytea) FROM PUBLIC;

COMMIT;

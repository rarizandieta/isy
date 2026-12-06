-- Isy — inicialización de PostgreSQL
-- Una sola instancia (un volumen), pero UNA BASE DE DATOS POR MICROSERVICIO
-- para aislamiento lógico. Sin FK entre bases de servicios distintos.
--
-- Se ejecuta automáticamente la primera vez que arranca el contenedor
-- (docker-entrypoint-initdb.d). Si cambias esto, recrea el volumen pgdata.

CREATE DATABASE identity;
CREATE DATABASE ministores;
CREATE DATABASE media;
-- `servicios` se crea aquí en volúmenes nuevos; en volúmenes que ya existían, el propio
-- servicio la crea al arrancar (src/database/migrate.ts: ensureDatabase).
CREATE DATABASE servicios;
-- shopping igual: el servicio también la crea al arrancar si el volumen ya existía.
CREATE DATABASE shopping;

-- (Futuro / prod) Roles por servicio con mínimo privilegio, por ejemplo:
--   CREATE ROLE identity_user LOGIN PASSWORD '...';
--   GRANT ALL PRIVILEGES ON DATABASE identity TO identity_user;
--   CREATE ROLE ministores_user LOGIN PASSWORD '...';
--   GRANT ALL PRIVILEGES ON DATABASE ministores TO ministores_user;

-- Motivone PVR database setup
-- Run once in pgAdmin Query Tool while connected as a PostgreSQL administrator.
-- Before running, replace the placeholder password below with a strong private password.

CREATE ROLE motivone_owner
    LOGIN
    PASSWORD 'REPLACE_WITH_A_STRONG_PRIVATE_PASSWORD';

CREATE DATABASE motivone_dev
    OWNER motivone_owner;

-- 在专用实例的 postgres 库执行。相对路径由实例在 pg_location 下管理。
CREATE TABLESPACE ts_online RELATIVE LOCATION 'campus_online';
CREATE TABLESPACE ts_normal RELATIVE LOCATION 'campus_normal';
CREATE TABLESPACE ts_archive RELATIVE LOCATION 'campus_archive';
CREATE DATABASE campus WITH ENCODING 'UTF8' DBCOMPATIBILITY 'PG' TABLESPACE ts_normal;
ALTER DATABASE campus SET search_path TO registry,teaching,affairs,public;

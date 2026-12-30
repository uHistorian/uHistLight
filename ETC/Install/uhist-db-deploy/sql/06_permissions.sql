-- uHistorian deployment: object permissions
:on error exit
USE [UHIST];
GO
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
GO
-- EXECUTE on every stored procedure of the dbo schema (present and future)
GRANT EXECUTE ON SCHEMA::[dbo] TO [uhdb_admin];
GRANT EXECUTE ON SCHEMA::[dbo] TO [uhdb_web];
GRANT EXECUTE ON SCHEMA::[dbo] TO [uhdb_rest];
GRANT EXECUTE ON SCHEMA::[dbo] TO [uhdb_service];
GO

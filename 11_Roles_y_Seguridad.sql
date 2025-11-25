-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Melgarejo, Francisco Sebastian - 45419275
-------------------------------------------------
-- SCRIPT 11: Seguridad - Roles y Permisos
-------------------------------------------------
USE Com2900G07;
GO

PRINT '>>> CONFIGURANDO SEGURIDAD <<<';

-- 1. Roles de Base de Datos
CREATE ROLE Rol_AdminGeneral;
CREATE ROLE Rol_AdminBancario;
CREATE ROLE Rol_AdminOperativo;
CREATE ROLE Rol_Sistemas;
GO

-- 2. Permisos

-- A. ADMIN GENERAL (Actualización UF, Reportes, NO Bancos)
GRANT SELECT, INSERT, UPDATE ON SCHEMA::Personas TO Rol_AdminGeneral;
GRANT SELECT, INSERT, UPDATE ON SCHEMA::Core TO Rol_AdminGeneral;
GRANT EXECUTE ON SCHEMA::Finanzas TO Rol_AdminGeneral; -- Para reportes
DENY SELECT, INSERT, UPDATE ON Finanzas.Pago TO Rol_AdminGeneral; -- Restricción explícita
DENY SELECT, INSERT, UPDATE ON Finanzas.CotizacionDolar TO Rol_AdminGeneral;

-- B. ADMIN BANCARIO (Solo Importación Bancaria y Pagos)
GRANT SELECT, INSERT, UPDATE ON Finanzas.Pago TO Rol_AdminBancario;
GRANT EXECUTE ON Finanzas.sp_Importar_PagosRecibidos TO Rol_AdminBancario;
GRANT EXECUTE ON Finanzas.sp_ActualizarCotizacionDolar TO Rol_AdminBancario;
GRANT SELECT ON SCHEMA::Finanzas TO Rol_AdminBancario;

-- C. ADMIN OPERATIVO (Actualización UF, Reportes, NO Bancos)
GRANT SELECT, UPDATE ON SCHEMA::Core TO Rol_AdminOperativo;
GRANT SELECT ON SCHEMA::Gastos TO Rol_AdminOperativo;
GRANT EXECUTE ON SCHEMA::Finanzas TO Rol_AdminOperativo; -- Reportes
DENY UPDATE, INSERT ON Finanzas.Pago TO Rol_AdminOperativo;

-- D. SISTEMAS (Todo + DDL + Backups)
GRANT CONTROL TO Rol_Sistemas; -- Control total sobre la DB
GO

-- 3. Usuarios de Prueba (Login + User)
-- (La contraseña debe cumplir políticas de complejidad)
IF NOT EXISTS(SELECT name FROM sys.sql_logins WHERE name = 'User_Operativo')
BEGIN
    CREATE LOGIN User_Operativo WITH PASSWORD = 'Password123!';
    CREATE USER User_Operativo FOR LOGIN User_Operativo;
    ALTER ROLE Rol_AdminOperativo ADD MEMBER User_Operativo;
END

IF NOT EXISTS(SELECT name FROM sys.sql_logins WHERE name = 'User_Bancario')
BEGIN
    CREATE LOGIN User_Bancario WITH PASSWORD = 'Password123!';
    CREATE USER User_Bancario FOR LOGIN User_Bancario;
    ALTER ROLE Rol_AdminBancario ADD MEMBER User_Bancario;
END

PRINT 'Roles y Usuarios creados correctamente.';
GO
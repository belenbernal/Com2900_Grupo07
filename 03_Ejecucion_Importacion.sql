-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Melgarejo, Francisco Sebastian - 45419275
-------------------------------------------------
-- Ejecución de los Store Procedures para
-- la importación de los datos.
-------------------------------------------------

USE Com2900G07;
GO

DECLARE @RutaBase NVARCHAR(1000) = 'C:\SQL_Import\';

DECLARE @RutaExcel         NVARCHAR(1000) = @RutaBase + 'datos varios.xlsx'; 
DECLARE @RutaPersonas      NVARCHAR(1000) = @RutaBase + 'Inquilino-propietarios-datos.csv';
DECLARE @RutaUF_TXT        NVARCHAR(1000) = @RutaBase + 'UF por consorcio.txt';
DECLARE @RutaAsignacionUF  NVARCHAR(1000) = @RutaBase + 'Inquilino-propietarios-UF.csv';
DECLARE @RutaPagos         NVARCHAR(1000) = @RutaBase + 'pagos_consorcios.csv';
DECLARE @RutaGastosJSON    NVARCHAR(1000) = @RutaBase + 'Servicios.Servicios.json';

-- 1. Consorcios (Lee del XLSX)
PRINT '1. Importación de Consorcios (Excel)...';
EXEC Core.sp_Importar_Consorcios @RutaArchivo = @RutaExcel;
PRINT '-------------------------------------------------';

-- 2. Proveedores (Lee del XLSX)
PRINT '2. Importación de Proveedores (Excel)...';
EXEC Gastos.sp_Importar_ProveedoresYCategorias @RutaArchivo = @RutaExcel;
PRINT '-------------------------------------------------';

-- 3. Unidades Funcionales (TXT)
PRINT '3. Importación de Unidades Funcionales...';
EXEC Core.sp_Importar_UnidadesYAdicionales @RutaArchivo = @RutaUF_TXT;
PRINT '-------------------------------------------------';

-- 4. Personas (CSV)
PRINT '4. Importación de Personas...';
EXEC Personas.sp_Importar_Personas @RutaArchivo = @RutaPersonas;
PRINT '-------------------------------------------------';

-- 5. Relación (CSV)
PRINT '5. Vinculación de Personas con Unidades...';
EXEC Personas.sp_Relacionar_PersonasUnidades @RutaArchivo = @RutaAsignacionUF;
PRINT '-------------------------------------------------';

-- 6. Gastos (JSON)
PRINT '6. Procesamiento de Gastos Ordinarios...';
EXEC Gastos.sp_Procesar_GastosOrdinarios @RutaArchivo = @RutaGastosJSON;
PRINT '-------------------------------------------------';

-- 7. Pagos (CSV)
PRINT '7. Importación de Pagos Bancarios...';
EXEC Finanzas.sp_Importar_PagosRecibidos @RutaArchivo = @RutaPagos;
PRINT '-------------------------------------------------';

PRINT 'PROCESO FINALIZADO';
GO
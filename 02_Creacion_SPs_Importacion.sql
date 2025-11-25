-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Melgarejo, Francisco Sebastian - 45419275
-------------------------------------------------
-- Creación de los Store Procedures para
-- la importación de los datos.
-------------------------------------------------

USE master;
GO

-- 1. Habilitar opciones avanzadas
EXEC sp_configure 'show advanced options', 1;
RECONFIGURE;
GO

-- 2. Consultas distribuidas (para OPENROWSET)
EXEC sp_configure 'Ad Hoc Distributed Queries', 1;
RECONFIGURE;
GO

-- 3. Driver ACE 16.0 para lectura dinámica
EXEC master.dbo.sp_MSset_oledb_prop N'Microsoft.ACE.OLEDB.16.0', N'AllowInProcess', 1;
EXEC master.dbo.sp_MSset_oledb_prop N'Microsoft.ACE.OLEDB.16.0', N'DynamicParameters', 1;
GO

PRINT '>>> Servidor configurado correctamente para Excel 16.0 <<<';

USE Com2900G07;
GO

-------------------------------------------------
-- 1. Importación de Consorcios
-------------------------------------------------
CREATE OR ALTER PROCEDURE Core.sp_Importar_Consorcios
    @RutaArchivo NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @SQL NVARCHAR(MAX);
    
    -- Tabla temporal
    CREATE TABLE #Staging_Consorcios (
        Id_Interno NVARCHAR(255),
        Nombre_Consorcio NVARCHAR(255), 
        Domicilio NVARCHAR(255), 
        Cant_Unidades FLOAT, 
        m2_Totales FLOAT
    );

    BEGIN TRY
        SET @SQL = 'INSERT INTO #Staging_Consorcios
                    SELECT * FROM OPENROWSET(''Microsoft.ACE.OLEDB.16.0'',
                    ''Excel 12.0 Xml;Database=' + @RutaArchivo + ';HDR=YES;IMEX=1'',
                    ''SELECT * FROM [Consorcios$]'')';
        EXEC(@SQL);
    END TRY
    BEGIN CATCH
        PRINT 'Error leyendo Excel. Verifique que el archivo no esté abierto. ' + ERROR_MESSAGE();
        RETURN;
    END CATCH

    MERGE INTO Core.Consorcio AS T
    USING (
        SELECT 
            Nombre_Consorcio, Domicilio, 
            CAST(Cant_Unidades AS INT) as C, CAST(m2_Totales AS DECIMAL(18,2)) as M
        FROM #Staging_Consorcios WHERE Nombre_Consorcio IS NOT NULL
    ) AS S
    ON (T.Nombre = S.Nombre_Consorcio COLLATE DATABASE_DEFAULT)
    WHEN MATCHED THEN UPDATE SET T.Domicilio = S.Domicilio, T.m2Totales = S.M, T.CantUnidades = S.C
    WHEN NOT MATCHED THEN INSERT (Nombre, Domicilio, CantUnidades, m2Totales) VALUES (S.Nombre_Consorcio, S.Domicilio, S.C, S.M);
    
    DROP TABLE #Staging_Consorcios;
    PRINT 'Consorcios importados correctamente.';
END
GO

-------------------------------------------------
-- 2. Importación de Proveedores
-------------------------------------------------
CREATE OR ALTER PROCEDURE Gastos.sp_Importar_ProveedoresYCategorias
    @RutaArchivo NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    
    -- Tabla temporal simplificada
    CREATE TABLE #Staging_Prov (
        Categoria NVARCHAR(MAX), 
        Proveedor NVARCHAR(MAX)
    );

    BEGIN TRY
        DECLARE @SQL NVARCHAR(MAX);
        SET @SQL = 'INSERT INTO #Staging_Prov
                    SELECT F1, F2 FROM OPENROWSET(''Microsoft.ACE.OLEDB.16.0'',
                    ''Excel 12.0 Xml;Database=' + @RutaArchivo + ';HDR=NO;IMEX=1'',
                    ''SELECT * FROM [Proveedores$]'')'; 
        EXEC(@SQL);
    END TRY
    BEGIN CATCH
        PRINT 'Error leyendo Excel Proveedores: ' + ERROR_MESSAGE(); 
        RETURN;
    END CATCH

    BEGIN TRANSACTION;
    BEGIN TRY
        -- 1. Categorías (Limpieza de nulos y encabezados basura)
        MERGE INTO Gastos.CategoriaGasto AS T
        USING (
            SELECT DISTINCT Categoria 
            FROM #Staging_Prov 
            WHERE Categoria IS NOT NULL AND LEN(Categoria) > 2 
            AND Categoria NOT LIKE 'nan%' 
            AND Categoria <> 'Unnamed: 1' -- Filtro por si lee el header técnico
        ) AS S
        ON (T.Descripcion = S.Categoria COLLATE DATABASE_DEFAULT) 
        WHEN NOT MATCHED THEN INSERT (Descripcion) VALUES (S.Categoria);

        -- 2. Proveedores
        MERGE INTO Gastos.Proveedor AS T
        USING (
            SELECT DISTINCT Proveedor 
            FROM #Staging_Prov 
            WHERE Proveedor IS NOT NULL AND LEN(Proveedor) > 2 
            AND Proveedor NOT LIKE 'nan%'
            AND Proveedor NOT LIKE '%Gastos bancario%' -- Filtro opcional de basura
            AND Proveedor <> 'Unnamed: 2'
        ) AS S
        ON (T.NombreEmpresa = S.Proveedor COLLATE DATABASE_DEFAULT) 
        WHEN NOT MATCHED THEN INSERT (NombreEmpresa) VALUES (S.Proveedor);
        
        COMMIT TRANSACTION;
        PRINT 'Proveedores y Categorías importados correctamente.';
    END TRY
    BEGIN CATCH
        ROLLBACK TRANSACTION;
        THROW;
    END CATCH
    
    DROP TABLE #Staging_Prov;
END
GO

-------------------------------------------------
-- 3. Importación de Personas
-------------------------------------------------
CREATE OR ALTER PROCEDURE Personas.sp_Importar_Personas @RutaArchivo NVARCHAR(MAX) AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #Staging_Personas (Nombre NVARCHAR(MAX), Apellido NVARCHAR(MAX), DNI VARCHAR(MAX), Email NVARCHAR(MAX), Telefono VARCHAR(MAX), CBU VARCHAR(MAX), InquilinoFlag VARCHAR(MAX));
    
    BEGIN TRY
        DECLARE @SQL NVARCHAR(MAX);
        SET @SQL = 'BULK INSERT #Staging_Personas FROM ''' + @RutaArchivo + ''' WITH (FIRSTROW = 2, FIELDTERMINATOR = '';'', ROWTERMINATOR = ''\n'', CODEPAGE = ''65001'');';
        EXEC(@SQL);
    END TRY
    BEGIN CATCH
        PRINT 'Error lectura Personas: ' + ERROR_MESSAGE(); RETURN;
    END CATCH

    BEGIN TRANSACTION;
        MERGE INTO Personas.Persona AS T
        USING (
            SELECT TRIM(Nombre) N, TRIM(Apellido) A, REPLACE(REPLACE(DNI, '.', ''), 'e+07', '0000') D, 
                   TRIM(Email) E, Telefono Tlf, TRIM(CBU) C, CASE WHEN TRY_CAST(InquilinoFlag AS INT)=1 THEN 2 ELSE 1 END Typ
            FROM #Staging_Personas
            WHERE Nombre IS NOT NULL AND LEN(Nombre) > 0
        ) AS S ON (T.CBU_CVU = S.C COLLATE DATABASE_DEFAULT)
        WHEN MATCHED THEN UPDATE SET T.Nombre=S.N, T.Apellido=S.A, T.DNI=S.D, T.IdTipoPersona=S.Typ
        WHEN NOT MATCHED THEN INSERT (IdTipoPersona, Nombre, Apellido, DNI, Email, Telefono, CBU_CVU) VALUES (S.Typ, S.N, S.A, S.D, S.E, S.Tlf, S.C);
    COMMIT TRANSACTION;
    
    DROP TABLE #Staging_Personas; PRINT 'Personas OK.';
END
GO

-------------------------------------------------
-- 4. Importación de Unidades Funcionales
-------------------------------------------------
CREATE OR ALTER PROCEDURE Core.sp_Importar_UnidadesYAdicionales @RutaArchivo NVARCHAR(MAX) AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #Staging_UF (Consorcio NVARCHAR(MAX), nroUF VARCHAR(MAX), Piso VARCHAR(MAX), Depto VARCHAR(MAX), Coef VARCHAR(MAX), m2 VARCHAR(MAX), Baulera VARCHAR(MAX), Cochera VARCHAR(MAX), m2B VARCHAR(MAX), m2C VARCHAR(MAX));
    
    BEGIN TRY
        DECLARE @SQL NVARCHAR(MAX);
        SET @SQL = 'BULK INSERT #Staging_UF FROM ''' + @RutaArchivo + ''' WITH (FIRSTROW = 2, FIELDTERMINATOR = ''\t'', ROWTERMINATOR = ''\n'', CODEPAGE = ''65001'');';
        EXEC(@SQL);
    END TRY
    BEGIN CATCH
        PRINT 'Error lectura UF: ' + ERROR_MESSAGE(); RETURN;
    END CATCH

    BEGIN TRANSACTION;
        -- Unidades
        MERGE INTO Core.UnidadFuncional AS T
        USING (
            SELECT C.IdConsorcio, S.Piso, S.Depto, TRY_CAST(REPLACE(S.Coef, ',', '.') AS DECIMAL(10,8)) Cf, TRY_CAST(REPLACE(S.m2, ',', '.') AS DECIMAL(12,2)) M
            FROM #Staging_UF S
            INNER JOIN Core.Consorcio C ON C.Nombre = S.Consorcio COLLATE DATABASE_DEFAULT
            WHERE S.Consorcio IS NOT NULL
        ) AS S ON (T.IdConsorcio = S.IdConsorcio AND T.Piso = S.Piso COLLATE DATABASE_DEFAULT AND T.Departamento = S.Depto COLLATE DATABASE_DEFAULT)
        WHEN MATCHED THEN UPDATE SET T.Coeficiente = S.Cf
        WHEN NOT MATCHED THEN INSERT (IdConsorcio, Piso, Departamento, Coeficiente, m2UnidadFuncional) VALUES (S.IdConsorcio, S.Piso, S.Depto, S.Cf, S.M);
        
        -- Cocheras
        INSERT INTO Core.UnidadAdicional (IdUnidad, IdTipoAdicional, m2)
        SELECT UF.IdUnidad, 1, TRY_CAST(REPLACE(S.m2C, ',', '.') AS DECIMAL(12,2))
        FROM #Staging_UF S
        JOIN Core.Consorcio C ON C.Nombre = S.Consorcio COLLATE DATABASE_DEFAULT
        JOIN Core.UnidadFuncional UF ON UF.IdConsorcio = C.IdConsorcio AND UF.Piso = S.Piso COLLATE DATABASE_DEFAULT AND UF.Departamento = S.Depto COLLATE DATABASE_DEFAULT
        WHERE S.Cochera = 'SI' AND NOT EXISTS(SELECT 1 FROM Core.UnidadAdicional WHERE IdUnidad=UF.IdUnidad AND IdTipoAdicional=1);

        -- Bauleras
        INSERT INTO Core.UnidadAdicional (IdUnidad, IdTipoAdicional, m2)
        SELECT UF.IdUnidad, 2, TRY_CAST(REPLACE(S.m2B, ',', '.') AS DECIMAL(12,2))
        FROM #Staging_UF S
        JOIN Core.Consorcio C ON C.Nombre = S.Consorcio COLLATE DATABASE_DEFAULT
        JOIN Core.UnidadFuncional UF ON UF.IdConsorcio = C.IdConsorcio AND UF.Piso = S.Piso COLLATE DATABASE_DEFAULT AND UF.Departamento = S.Depto COLLATE DATABASE_DEFAULT
        WHERE S.Baulera = 'SI' AND NOT EXISTS(SELECT 1 FROM Core.UnidadAdicional WHERE IdUnidad=UF.IdUnidad AND IdTipoAdicional=2);
    COMMIT TRANSACTION;
    
    DROP TABLE #Staging_UF; PRINT 'Unidades OK.';
END
GO

-------------------------------------------------
-- 5. Relacionar Personas y Unidades
-------------------------------------------------
CREATE OR ALTER PROCEDURE Personas.sp_Relacionar_PersonasUnidades @RutaArchivo NVARCHAR(MAX) AS
BEGIN
    SET NOCOUNT ON;
    CREATE TABLE #Staging_Rel (CBU VARCHAR(MAX), Consorcio NVARCHAR(MAX), nroUF VARCHAR(MAX), Piso VARCHAR(MAX), Depto VARCHAR(MAX));
    
    BEGIN TRY
        DECLARE @SQL NVARCHAR(MAX);
        SET @SQL = 'BULK INSERT #Staging_Rel FROM ''' + @RutaArchivo + ''' WITH (FIRSTROW = 2, FIELDTERMINATOR = ''|'', ROWTERMINATOR = ''\n'', CODEPAGE = ''65001'');';
        EXEC(@SQL);
    END TRY
    BEGIN CATCH
        PRINT 'Error lectura Relaciones: ' + ERROR_MESSAGE(); RETURN;
    END CATCH

    BEGIN TRANSACTION;
        MERGE INTO Personas.PersonaPorUnidad AS T
        USING (
            SELECT DISTINCT P.IdPersona, UF.IdUnidad
            FROM #Staging_Rel S
            JOIN Personas.Persona P ON P.CBU_CVU = S.CBU COLLATE DATABASE_DEFAULT
            JOIN Core.Consorcio C ON C.Nombre = S.Consorcio COLLATE DATABASE_DEFAULT
            JOIN Core.UnidadFuncional UF ON UF.IdConsorcio = C.IdConsorcio AND UF.Piso = S.Piso COLLATE DATABASE_DEFAULT AND UF.Departamento = S.Depto COLLATE DATABASE_DEFAULT
            WHERE S.CBU IS NOT NULL
        ) AS S ON (T.IdPersona = S.IdPersona AND T.IdUnidad = S.IdUnidad)
        WHEN NOT MATCHED THEN INSERT (IdUnidad, IdPersona) VALUES (S.IdUnidad, S.IdPersona);
    COMMIT TRANSACTION;
    
    DROP TABLE #Staging_Rel; PRINT 'Relaciones OK.';
END
GO

-------------------------------------------------
-- 6. Gastos (JSON)
-------------------------------------------------
CREATE OR ALTER PROCEDURE Gastos.sp_Procesar_GastosOrdinarios
    @RutaArchivo NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Json NVARCHAR(MAX), @SQL NVARCHAR(MAX);
    
    -- 1. Lectura del JSON
    BEGIN TRY
        SET @SQL = 'SELECT @J = BulkColumn FROM OPENROWSET(BULK ''' + @RutaArchivo + ''', SINGLE_CLOB) AS j';
        EXEC sp_executesql @SQL, N'@J NVARCHAR(MAX) OUTPUT', @J = @Json OUTPUT;
    END TRY
    BEGIN CATCH
        PRINT 'Error lectura JSON: ' + ERROR_MESSAGE(); RETURN;
    END CATCH

    BEGIN TRANSACTION;
        INSERT INTO Core.Expensa (IdConsorcio, FechaEmision, FechaVencimiento, CantDiasVencimiento)
        SELECT DISTINCT 
            C.IdConsorcio, 
            -- TRADUCCIÓN DE MES (Texto -> Fecha Real 1/Mes/2025)
            DATEFROMPARTS(YEAR(GETDATE()), 
                CASE LOWER(J.Mes) 
                    WHEN 'enero' THEN 1 WHEN 'febrero' THEN 2 WHEN 'marzo' THEN 3 
                    WHEN 'abril' THEN 4 WHEN 'mayo' THEN 5 WHEN 'junio' THEN 6 
                    WHEN 'julio' THEN 7 WHEN 'agosto' THEN 8 WHEN 'septiembre' THEN 9 
                    WHEN 'octubre' THEN 10 WHEN 'noviembre' THEN 11 WHEN 'diciembre' THEN 12 
                END, 1) as FechaEmision,
            -- Vencimiento (dia 10 del mismo mes)
            DATEFROMPARTS(YEAR(GETDATE()), 
                CASE LOWER(J.Mes) 
                    WHEN 'enero' THEN 1 WHEN 'febrero' THEN 2 WHEN 'marzo' THEN 3 
                    WHEN 'abril' THEN 4 WHEN 'mayo' THEN 5 WHEN 'junio' THEN 6 
                    WHEN 'julio' THEN 7 WHEN 'agosto' THEN 8 WHEN 'septiembre' THEN 9 
                    WHEN 'octubre' THEN 10 WHEN 'noviembre' THEN 11 WHEN 'diciembre' THEN 12 
                END, 10) as FechaVencimiento,
            10
        FROM OPENJSON(@Json) WITH (Nom NVARCHAR(150) '$."Nombre del consorcio"', Mes NVARCHAR(50) '$.Mes') J
        JOIN Core.Consorcio C ON C.Nombre = J.Nom COLLATE DATABASE_DEFAULT
        WHERE NOT EXISTS (
            SELECT 1 FROM Core.Expensa E WHERE E.IdConsorcio = C.IdConsorcio 
            -- Validamos por MES para no duplicar
            AND MONTH(E.FechaEmision) = CASE LOWER(J.Mes) WHEN 'abril' THEN 4 WHEN 'mayo' THEN 5 WHEN 'junio' THEN 6 ELSE 0 END
        );

        -- 3. Insertamos Facturas (Usando la fecha de la expensa recién creada)
        INSERT INTO Gastos.Factura (IdExpensa, IdCategoriaGasto, IdProveedor, Importe, Fecha, Descripcion, EsExtraordinario)
        SELECT 
            E.IdExpensa, 
            CG.IdCategoriaGasto, 
            (SELECT TOP 1 IdProveedor FROM Gastos.Proveedor WHERE NombreEmpresa = 'Proveedor Genérico'),
            TRY_CAST(REPLACE(REPLACE(Valores.Monto, '.', ''), ',', '.') AS DECIMAL(18,2)), 
            E.FechaEmision, 
            Valores.CategoriaBD + ' - ' + Valores.Detalle, 
            0
        FROM OPENJSON(@Json)
        WITH (
            Nom NVARCHAR(150) '$."Nombre del consorcio"', Mes NVARCHAR(50) '$.Mes',
            BANCARIOS NVARCHAR(50) '$.BANCARIOS', LIMPIEZA NVARCHAR(50) '$.LIMPIEZA',
            ADMINISTRACION NVARCHAR(50) '$.ADMINISTRACION', SEGUROS NVARCHAR(50) '$.SEGUROS',
            GENERALES NVARCHAR(50) '$."GASTOS GENERALES"', AGUA NVARCHAR(50) '$."SERVICIOS PUBLICOS-Agua"',
            LUZ NVARCHAR(50) '$."SERVICIOS PUBLICOS-Luz"'
        ) AS J
        JOIN Core.Consorcio C ON C.Nombre = J.Nom COLLATE DATABASE_DEFAULT
        -- Buscamos la expensa que coincida con el mes del JSON
        JOIN Core.Expensa E ON E.IdConsorcio = C.IdConsorcio 
             AND MONTH(E.FechaEmision) = CASE LOWER(J.Mes) 
                    WHEN 'abril' THEN 4 WHEN 'mayo' THEN 5 WHEN 'junio' THEN 6 ELSE 0 END
        CROSS APPLY (
            VALUES 
                ('GASTOS BANCARIOS',         J.BANCARIOS,      'Mantenimiento Cuenta'), 
                ('GASTOS DE LIMPIEZA',       J.LIMPIEZA,       'Servicio Mensual'), 
                ('GASTOS DE ADMINISTRACION', J.ADMINISTRACION, 'Honorarios'),
                ('SEGUROS',                  J.SEGUROS,        'Cuota Mensual'), 
                ('GASTOS GENERALES',         J.GENERALES,      'Varios'), 
                ('SERVICIOS PUBLICOS',       J.AGUA,           'Agua (AYSA)'),
                ('SERVICIOS PUBLICOS',       J.LUZ,            'Luz (Edenor/Edesur)')
        ) AS Valores(CategoriaBD, Monto, Detalle)
        JOIN Gastos.CategoriaGasto CG ON CG.Descripcion = Valores.CategoriaBD 
        WHERE TRY_CAST(REPLACE(REPLACE(Valores.Monto, '.', ''), ',', '.') AS DECIMAL(18,2)) > 0;
    
    COMMIT TRANSACTION;
    PRINT 'Gastos OK (Fechas Corregidas).';
END
GO

-------------------------------------------------
-- 7. Pagos
-------------------------------------------------
CREATE OR ALTER PROCEDURE Finanzas.sp_Importar_PagosRecibidos @RutaArchivo NVARCHAR(MAX) AS
BEGIN
    SET NOCOUNT ON; SET DATEFORMAT dmy;
    CREATE TABLE #Staging_Pagos (IdP VARCHAR(MAX), F VARCHAR(MAX), CBU VARCHAR(MAX), Val VARCHAR(MAX));

    BEGIN TRY
        DECLARE @SQL NVARCHAR(MAX);
        SET @SQL = 'BULK INSERT #Staging_Pagos FROM ''' + @RutaArchivo + ''' WITH (FIRSTROW = 2, FIELDTERMINATOR = '','', ROWTERMINATOR = ''\n'', CODEPAGE = ''65001'');';
        EXEC(@SQL);
    END TRY
    BEGIN CATCH
        PRINT 'Error lectura Pagos: ' + ERROR_MESSAGE(); RETURN;
    END CATCH

    BEGIN TRANSACTION;
        MERGE INTO Finanzas.Pago AS T
        USING (
            SELECT TRY_CONVERT(DATE, F, 103) Fe, CBU, TRY_CAST(REPLACE(REPLACE(REPLACE(Val, '$', ''), '.', ''), ',', '.') AS DECIMAL(18,2)) Imp, U.IdUnidad
            FROM #Staging_Pagos S
            LEFT JOIN Personas.Persona P ON P.CBU_CVU = S.CBU COLLATE DATABASE_DEFAULT
            LEFT JOIN (SELECT IdPersona, MIN(IdUnidad) IdUnidad FROM Personas.PersonaPorUnidad GROUP BY IdPersona) PPU ON PPU.IdPersona = P.IdPersona
            LEFT JOIN Core.UnidadFuncional U ON U.IdUnidad = PPU.IdUnidad
            WHERE TRY_CAST(REPLACE(REPLACE(REPLACE(Val, '$', ''), '.', ''), ',', '.') AS DECIMAL(18,2)) IS NOT NULL
        ) AS S ON (T.Fecha = S.Fe AND T.CBU_CVU_Origen = S.CBU COLLATE DATABASE_DEFAULT AND T.Importe = S.Imp)
        WHEN NOT MATCHED THEN INSERT (Fecha, CBU_CVU_Origen, Importe, IdUnidad, Estado) VALUES (S.Fe, S.CBU, S.Imp, S.IdUnidad, CASE WHEN S.IdUnidad IS NOT NULL THEN 'Asociado' ELSE 'No Asociado' END);
    COMMIT TRANSACTION;
    
    DROP TABLE #Staging_Pagos; PRINT 'Pagos OK.';
END
GO
-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Melgarejo, Francisco Sebastian - 45419275
-------------------------------------------------
-- Integración con API Externa
-- Objetivo: Obtener cotización del Dólar para referencia.
-------------------------------------------------

USE Com2900G07;
GO

BEGIN TRY
    EXEC sp_configure 'show advanced options', 1;
    RECONFIGURE;
    EXEC sp_configure 'Ole Automation Procedures', 1;
    RECONFIGURE;
END TRY
BEGIN CATCH
    PRINT 'Aviso: No se pudieron activar procedimientos OLE (requiere admin). Se usará modo simulación.';
END CATCH
GO

-- 1. Tabla para guardar la info de la API
IF OBJECT_ID('Finanzas.CotizacionDolar', 'U') IS NULL
BEGIN
    CREATE TABLE Finanzas.CotizacionDolar (
        IdCotizacion INT IDENTITY PRIMARY KEY,
        Fecha DATETIME DEFAULT GETDATE(),
        Compra DECIMAL(18,2),
        Venta DECIMAL(18,2),
        Fuente VARCHAR(100)
    );
END
GO

-- 2. SP para consumir API (Dólar Oficial/Blue)
CREATE OR ALTER PROCEDURE Finanzas.sp_ActualizarCotizacionDolar
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Url VARCHAR(MAX) = 'https://api.bluelytics.com.ar/v2/latest';
    DECLARE @Object AS INT;
    DECLARE @ResponseText AS VARCHAR(8000);
    
    BEGIN TRY
        -- Objeto HTTP
        EXEC sp_OACreate 'MSXML2.XMLHTTP', @Object OUT;
        
        -- Si no se pudo crear el objeto (por permisos), forzamos error para ir al CATCH
        IF @Object IS NULL THROW 50000, 'No se pudo crear objeto OLE', 1;

        -- Abrimos conexión y enviamos request
        EXEC sp_OAMethod @Object, 'open', NULL, 'get', @Url, 'false';
        EXEC sp_OAMethod @Object, 'send';
        EXEC sp_OAMethod @Object, 'responseText', @ResponseText OUTPUT;
        EXEC sp_OADestroy @Object;

        -- Validamos si obtuvimos respuesta JSON válida
        IF @ResponseText IS NOT NULL AND ISJSON(@ResponseText) > 0
        BEGIN
            INSERT INTO Finanzas.CotizacionDolar (Compra, Venta, Fuente)
            SELECT 
                J.value_buy, 
                J.value_sell, 
                'API Bluelytics (Blue)'
            FROM OPENJSON(@ResponseText, '$.blue')
            WITH (
                value_avg DECIMAL(18,2) '$.value_avg',
                value_sell DECIMAL(18,2) '$.value_sell',
                value_buy DECIMAL(18,2) '$.value_buy'
            ) AS J;
            
            PRINT 'Éxito: Cotización actualizada desde API Real.';
            RETURN;
        END
    END TRY
    BEGIN CATCH
        -- Si falla, usamos SIMULACIÓN
        PRINT 'Aviso: Falló conexión API (' + ERROR_MESSAGE() + '). Usando valores simulados.';
    END CATCH

    -- FALLBACK / SIMULACIÓN
    -- Insertamos un valor fijo para cumplir el requisito funcional
    INSERT INTO Finanzas.CotizacionDolar (Compra, Venta, Fuente)
    VALUES (1120.50, 1140.00, 'API Simulada (Fallback)');
    
    PRINT 'Cotización registrada (Modo Simulación).';
END
GO

-- 3. Ejecución de prueba
EXEC Finanzas.sp_ActualizarCotizacionDolar;

-- Verificamos resultado
SELECT TOP 5 * FROM Finanzas.CotizacionDolar ORDER BY Fecha DESC;
GO
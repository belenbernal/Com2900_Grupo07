-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Melgarejo, Francisco Sebastian - 45419275
-------------------------------------------------
-- Encriptación de Datos (Column Level Encryption)
-- Objetivo: Cifrar CBU de la tabla Personas.
-------------------------------------------------
USE Com2900G07;
GO

PRINT 'INICIANDO PROCESO DE ENCRIPTACIÓN';

-- 1. Master Key y Certificado
IF NOT EXISTS (SELECT * FROM sys.symmetric_keys WHERE name = '##MS_DatabaseMasterKey##')
BEGIN
    -- NOTA: Revisar
    CREATE MASTER KEY ENCRYPTION BY PASSWORD = 'Password_Segura_Grupo07_2025';
    PRINT '-> Master Key creada.';
END

IF NOT EXISTS (SELECT * FROM sys.certificates WHERE name = 'Certificado_Grupo07')
BEGIN
    CREATE CERTIFICATE Certificado_Grupo07 WITH SUBJECT = 'Certificado Datos Sensibles';
    PRINT '-> Certificado creado.';
END

-- 2. Llave Simétrica
IF NOT EXISTS (SELECT * FROM sys.symmetric_keys WHERE name = 'Llave_Simetrica_Datos')
BEGIN
    CREATE SYMMETRIC KEY Llave_Simetrica_Datos
    WITH ALGORITHM = AES_256
    ENCRYPTION BY CERTIFICATE Certificado_Grupo07;
    PRINT '-> Llave Simétrica creada.';
END
GO

-- 3. Agregamos columna para datos cifrados
IF NOT EXISTS(SELECT * FROM sys.columns WHERE Name = 'CBU_Cifrado' AND Object_ID = Object_ID('Personas.Persona'))
BEGIN
    ALTER TABLE Personas.Persona ADD CBU_Cifrado VARBINARY(MAX);
    PRINT '-> Columna CBU_Cifrado agregada.';
END
GO

-- 4. Migración de Datos (Texto Plano -> Cifrado)
OPEN SYMMETRIC KEY Llave_Simetrica_Datos DECRYPTION BY CERTIFICATE Certificado_Grupo07;

UPDATE Personas.Persona
SET CBU_Cifrado = EncryptByKey(Key_GUID('Llave_Simetrica_Datos'), CBU_CVU)
WHERE CBU_Cifrado IS NULL;

CLOSE SYMMETRIC KEY Llave_Simetrica_Datos;
PRINT '-> Datos migrados y cifrados exitosamente.';
GO

-- 5. Adaptamps Reporte de Morosos para Desencriptar 
-- Modificamos el SP para que abra la llave y muestre el dato real
CREATE OR ALTER PROCEDURE Finanzas.sp_Reporte_MorososXML
    @IdConsorcio INT,
    @MontoMinimoDeuda DECIMAL(18,2) = 0,
    @SoloPropietarios BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    -- Abrimos la llave para esta sesión
    OPEN SYMMETRIC KEY Llave_Simetrica_Datos DECRYPTION BY CERTIFICATE Certificado_Grupo07;

    SELECT TOP 3
        P.Nombre + ' ' + P.Apellido AS "@NombreCompleto",
        P.DNI AS "@DNI",
        
        CONVERT(VARCHAR(100), DecryptByKey(P.CBU_Cifrado)) AS "@CBU_Desencriptado",
        P.Email AS "Contacto/Email",
        SUM(D.Deuda) AS "DeudaTotal",
        C.Nombre AS "ConsorcioOrigen"
    FROM Finanzas.DetalleExpensaUnidad D
    JOIN Core.UnidadFuncional UF ON D.IdUnidad = UF.IdUnidad
    JOIN Core.Consorcio C ON UF.IdConsorcio = C.IdConsorcio
    JOIN Personas.PersonaPorUnidad PPU ON UF.IdUnidad = PPU.IdUnidad
    JOIN Personas.Persona P ON PPU.IdPersona = P.IdPersona
    WHERE C.IdConsorcio = @IdConsorcio
    AND D.Deuda > @MontoMinimoDeuda
    AND (@SoloPropietarios = 0 OR P.IdTipoPersona = 1)
    GROUP BY P.Nombre, P.Apellido, P.DNI, P.CBU_Cifrado, P.Email, P.Telefono, C.Nombre
    ORDER BY SUM(D.Deuda) DESC
    FOR XML PATH('Moroso'), ROOT('ListaMorosos');

    CLOSE SYMMETRIC KEY Llave_Simetrica_Datos;
END
GO

PRINT 'ELIMINANDO COLUMNA CBU/CVU DE TEXTO PLANO';

-- 1. Validar y Eliminar la columna original
IF EXISTS(SELECT * FROM sys.columns WHERE Name = 'CBU_CVU' AND Object_ID = OBJECT_ID('Personas.Persona'))
BEGIN
    -- Se elimina la columna de texto plano, ya que su contenido fue migrado y cifrado
    ALTER TABLE Personas.Persona DROP COLUMN CBU_CVU;
    PRINT '-> Columna CBU_CVU (Texto Plano) ELIMINADA exitosamente de Personas.Persona.';
END
ELSE
BEGIN
    PRINT '-> La columna CBU_CVU ya fue eliminada o no existe. Proceso de limpieza completo.';
END
GO

-- 2. Verificación Final (Muestra solo las columnas que quedan)
PRINT '--- VALIDACIÓN DE COLUMNAS RESTANTES (DEBE VERSE SOLO CBU_Cifrado) ---';
SELECT name
FROM sys.columns
WHERE object_id = OBJECT_ID('Personas.Persona')
AND name LIKE 'CBU%';
GO

PRINT 'PROCESO DE ENCRIPTACIÓN FINALIZADO';
GO


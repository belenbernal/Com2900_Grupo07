-------------------------------------------------
-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Perez Pacheco, Melanie Camila - 42930901
-------------------------------------------------
-- Creacion de la base de datos, los esquemas 
-- y las tablas.
-------------------------------------------------

------------------ CREACIÓN DE BBDD -------------------

/*USE master;
GO

-- Forzar modo SINGLE_USER y cerrar todas las conexiones
ALTER DATABASE Com2900G07
SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
GO

-- Eliminar la base
DROP DATABASE Com2900G07;
GO */

IF DB_ID('Com2900G07') IS NULL
    CREATE DATABASE Com2900G07 COLLATE Latin1_General_CI_AS;
GO  

USE Com2900G07;
GO

------------------ CREACIÓN DE ESQUEMAS -------------------
-- Separamos por dominios lógicos para mayor claridad y mantenibilidad

IF SCHEMA_ID('Core') IS NULL
    EXEC('CREATE SCHEMA Core'); -- Edificios, Unidades Funcionales, Expensas

IF SCHEMA_ID('Personas') IS NULL
    EXEC('CREATE SCHEMA Personas'); -- Personas, Empleados, Tipos
IF SCHEMA_ID('Gastos') IS NULL
    EXEC('CREATE SCHEMA Gastos'); -- Gastos de edificio y de unidad funcional
IF SCHEMA_ID('Finanzas') IS NULL
    EXEC('CREATE SCHEMA Finanzas'); -- Pagos y detalle de composición
GO

------------------ CREACIÓN DE TABLAS (EN ORDEN DE DEPENDENCIA) -------------------

-- NIVEL 1: Tablas "Maestras" que no dependen de otras.

IF OBJECT_ID('Core.Consorcio','U') IS NULL
BEGIN
    CREATE TABLE Core.Consorcio (
        IdConsorcio INT IDENTITY(1,1) PRIMARY KEY,
        Nombre NVARCHAR(150) NOT NULL,
        Domicilio NVARCHAR(250) NOT NULL,
        CantUnidades INT NOT NULL, 
        m2Totales DECIMAL(18, 2) NULL
    );
END
GO

IF OBJECT_ID('Personas.TipoPersona','U') IS NULL
BEGIN
    CREATE TABLE Personas.TipoPersona (
        IdTipoPersona INT IDENTITY(1,1) PRIMARY KEY,
        Tipo NVARCHAR(50) NOT NULL -- Ej: 'Propietario', 'Inquilino'
    );
END
GO

IF OBJECT_ID('Gastos.CategoriaGasto','U') IS NULL
BEGIN
    CREATE TABLE Gastos.CategoriaGasto (
        IdCategoriaGasto INT IDENTITY(1,1) PRIMARY KEY,
        Descripcion NVARCHAR(100) NOT NULL -- Ej: 'Servicios Públicos', 'Honorarios', 'Limpieza'
    );
END
GO

IF OBJECT_ID('Gastos.Proveedor','U') IS NULL
BEGIN
    CREATE TABLE Gastos.Proveedor (
        IdProveedor INT IDENTITY(1,1) PRIMARY KEY,
        NombreEmpresa NVARCHAR(150) NOT NULL,
        CUIT VARCHAR(13) NULL
    );
END
GO

IF OBJECT_ID('Core.TipoAdicional','U') IS NULL
BEGIN
    CREATE TABLE Core.TipoAdicional (
        IdTipoAdicional INT IDENTITY(1,1) PRIMARY KEY,
        Tipo VARCHAR(50) NOT NULL -- baulera, cochera, etc.
    );
END
GO

-- NIVEL 2: Tablas que dependen del NIVEL 1

IF OBJECT_ID('Personas.Persona','U') IS NULL
BEGIN
    CREATE TABLE Personas.Persona (
        IdPersona INT IDENTITY(1,1) PRIMARY KEY,
        IdTipoPersona INT NOT NULL,
        Nombre NVARCHAR(100) NOT NULL,
        Apellido NVARCHAR(100) NOT NULL,
        DNI VARCHAR(20) NULL,
        Email NVARCHAR(200) NULL,
        Telefono NVARCHAR(50) NULL,
        CBU_CVU VARCHAR(22) NULL,

        CONSTRAINT FK_Tipo_Persona FOREIGN KEY (IdTipoPersona) REFERENCES Personas.TipoPersona(IdTipoPersona)
    );
END
GO

IF OBJECT_ID('Core.UnidadFuncional','U') IS NULL
BEGIN
    CREATE TABLE Core.UnidadFuncional (
        IdUnidad INT IDENTITY(1,1) PRIMARY KEY,
        IdConsorcio INT NOT NULL,
        Piso VARCHAR(10) NULL,
        Departamento VARCHAR(10) NULL,
        Coeficiente DECIMAL(10, 8) NOT NULL,
        m2UnidadFuncional DECIMAL (12,2) NULL
        
        CONSTRAINT FK_UF_Consorcio FOREIGN KEY (IdConsorcio) REFERENCES Core.Consorcio(IdConsorcio),
        -- Clave única para identificar una UF dentro de un consorcio
        CONSTRAINT UQ_UnidadFuncional_Consorcio_Piso_Depto UNIQUE (IdConsorcio, Piso, Departamento)
    );
END
GO

IF OBJECT_ID('Core.Expensa','U') IS NULL
BEGIN
    CREATE TABLE Core.Expensa (
        IdExpensa INT IDENTITY(1,1) PRIMARY KEY,
        IdConsorcio INT NOT NULL,
        FechaEmision DATE NOT NULL DEFAULT GETDATE(),
        FechaVencimiento DATE NOT NULL,
        CantDiasVencimiento INT,

        CONSTRAINT FK_Expensa_Consorcio FOREIGN KEY (IdConsorcio) REFERENCES Core.Consorcio(IdConsorcio)
    );
END
GO

-- NIVEL 3: Tablas que dependen del NIVEL 2

IF OBJECT_ID('Core.UnidadAdicional','U') IS NULL
BEGIN
    CREATE TABLE Core.UnidadAdicional (
        IdAdicional INT IDENTITY(1,1) PRIMARY KEY,
        IdUnidad INT,
        IdTipoAdicional INT NOT NULL,
        m2 DECIMAL (12,2) NULL,

        CONSTRAINT FK_UnidadAdicional_UnidadFuncional FOREIGN KEY (IdUnidad) REFERENCES Core.UnidadFuncional(IdUnidad),
        CONSTRAINT FK_UnidadAdicional_TipoAdicional FOREIGN KEY (IdTipoAdicional) REFERENCES Core.TipoAdicional(IdTipoAdicional)
    );
END
GO

IF OBJECT_ID('Personas.PersonaPorUnidad','U') IS NULL
BEGIN
    CREATE TABLE Personas.PersonaPorUnidad (
        IdPersonaPorUF INT IDENTITY(1,1) PRIMARY KEY,
        IdUnidad INT NOT NULL,
        IdPersona INT NOT NULL,
                
        CONSTRAINT FK_PersonaPorUnidad_Persona FOREIGN KEY (IdPersona) REFERENCES Personas.Persona(IdPersona),
        CONSTRAINT FK_PersonaPorUnidad_Unidad FOREIGN KEY (IdUnidad) REFERENCES Core.UnidadFuncional(IdUnidad),

        -- Evita que se pueda asignar la misma persona a la misma unidad más de una vez
        CONSTRAINT UQ_PersonaPorUnidad_UnidadPersona UNIQUE (IdUnidad, IdPersona)
    );
END
GO

IF OBJECT_ID('Gastos.Factura','U') IS NULL
BEGIN
    CREATE TABLE Gastos.Factura (
        IdFactura INT IDENTITY(1,1) PRIMARY KEY,
        IdExpensa INT NOT NULL,
        IdCategoriaGasto INT NOT NULL,
        IdProveedor INT NOT NULL, 
        NroFactura VARCHAR(50) NULL,
        Fecha DATE NOT NULL,
        Descripcion NVARCHAR(255) NULL,
        Importe DECIMAL(18, 2) NOT NULL,
        EsExtraordinario BIT NOT NULL DEFAULT 0,
        -- Total de cuotas (para gastos extraordinarios)
        CuotasTotal INT NOT NULL DEFAULT 1,
        -- Cuota actual (para gastos extraordinarios)
        CuotaActual INT NOT NULL DEFAULT 1, 

        CONSTRAINT FK_Factura_Expensa FOREIGN KEY (IdExpensa) REFERENCES Core.Expensa(IdExpensa),
        CONSTRAINT FK_Factura_CategoriaGasto FOREIGN KEY (IdCategoriaGasto) REFERENCES Gastos.CategoriaGasto(IdCategoriaGasto),
        CONSTRAINT FK_Factura_Proveedor FOREIGN KEY (IdProveedor) REFERENCES Gastos.Proveedor(IdProveedor)
    );
END
GO

IF OBJECT_ID('Finanzas.DetalleExpensaUnidad','U') IS NULL
BEGIN
    -- Esta es la "boleta" individual
    CREATE TABLE Finanzas.DetalleExpensaUnidad (
        IdDetalleExpensaUnidad INT IDENTITY(1,1) PRIMARY KEY,
        IdExpensa INT NOT NULL,
        IdUnidad INT NOT NULL,
        
        SaldoAnterior DECIMAL(18, 2) NOT NULL DEFAULT 0,
        PagoRealizado DECIMAL(18, 2) NOT NULL DEFAULT 0,
        Deuda DECIMAL(18, 2) NOT NULL DEFAULT 0,
        InteresPorMora DECIMAL(18, 2) NOT NULL DEFAULT 0,
        ExpOrdinaria DECIMAL(18, 2) NOT NULL DEFAULT 0,
        ExpExtraordinaria DECIMAL(18, 2) NOT NULL DEFAULT 0,
        TotalPagar DECIMAL(18, 2) NOT NULL DEFAULT 0,

        FechaEmision DATE,
        MedioEnvio VARCHAR(20) NULL,
        FechaEnvio DATETIME2 NULL,

        CONSTRAINT FK_DetalleExpensaUnidad_Expensa FOREIGN KEY (IdExpensa) REFERENCES Core.Expensa(IdExpensa),
        CONSTRAINT FK_DetalleExpensaUnidad_UnidadFuncional FOREIGN KEY (IdUnidad) REFERENCES Core.UnidadFuncional(IdUnidad)
    );
END
GO

-- NIVEL 4: Tablas que dependen del NIVEL 3

IF OBJECT_ID('Finanzas.Pago','U') IS NULL
BEGIN
    CREATE TABLE Finanzas.Pago (
        IdPago INT IDENTITY(1,1) PRIMARY KEY,
        Fecha DATETIME2 NOT NULL,
        CBU_CVU_Origen VARCHAR(22) NOT NULL,
        Importe DECIMAL(18, 2) NOT NULL,
        IdUnidad INT NULL, 
        Estado VARCHAR(50) NOT NULL DEFAULT 'No Asociado', -- Ej: 'No Asociado', 'Asociado'

        CONSTRAINT FK_Pago_UnidadFuncional FOREIGN KEY (IdUnidad) REFERENCES Core.UnidadFuncional(IdUnidad)
    );
END
GO

-------------------------------------------------
-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Melgarejo, Francisco Sebastian - 45419275
-- Perez Pacheco, Melanie Camila - 42930901
-------------------------------------------------
-- Carga los datos maestros iniciales 
-- que son necesarios para la importación.
-------------------------------------------------


USE Com2900G07;
GO

MERGE INTO Personas.TipoPersona AS T
USING (VALUES
    (1, 'Propietario'),
    (2, 'Inquilino')
) AS S (IdTipoPersona, Tipo)
ON T.IdTipoPersona = S.IdTipoPersona
WHEN NOT MATCHED BY TARGET THEN
    INSERT (Tipo) VALUES (S.Tipo)
WHEN MATCHED AND T.Tipo <> S.Tipo THEN
    UPDATE SET T.Tipo = S.Tipo;
GO

MERGE INTO Core.TipoAdicional AS T
USING (VALUES
    (1, 'Cochera'),
    (2, 'Baulera')
) AS S (IdTipoAdicional, Tipo)
ON T.IdTipoAdicional = S.IdTipoAdicional
WHEN NOT MATCHED BY TARGET THEN
    INSERT (Tipo) VALUES (S.Tipo)
WHEN MATCHED AND T.Tipo <> S.Tipo THEN
    UPDATE SET T.Tipo = S.Tipo;
GO

-- Se cargan las categorías extraídas del JSON y del CSV de Proveedores
MERGE INTO Gastos.CategoriaGasto AS T
USING (VALUES
    ('BANCARIOS'),
    ('LIMPIEZA'),
    ('ADMINISTRACION'),
    ('SEGUROS'),
    ('GASTOS GENERALES'),
    ('SERVICIOS PUBLICOS-Agua'),
    ('SERVICIOS PUBLICOS-Luz'),
    ('GASTOS BANCARIOS'),
    ('GASTOS DE ADMINISTRACION'),
    ('GASTOS DE LIMPIEZA'),
    ('SERVICIOS PUBLICOS')
) AS S (Descripcion)
ON T.Descripcion = S.Descripcion
WHEN NOT MATCHED BY TARGET THEN
    INSERT (Descripcion) VALUES (S.Descripcion);
GO

MERGE INTO Gastos.Proveedor AS T
USING (VALUES
    ('Proveedor Genérico', NULL)
) AS S (NombreEmpresa, CUIT)
ON T.NombreEmpresa = S.NombreEmpresa 
WHEN NOT MATCHED BY TARGET THEN
    INSERT (NombreEmpresa, CUIT)
    VALUES (S.NombreEmpresa, S.CUIT);
GO

PRINT '>>> Carga de datos maestros completada. <<<';
GO
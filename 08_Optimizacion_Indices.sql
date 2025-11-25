-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Melgarejo, Francisco Sebastian - 45419275
-------------------------------------------------
-- Optimización con Índices
-------------------------------------------------
USE Com2900G07;
GO

-- 1. Índices para Gastos (Búsquedas por Fecha y Categoría)
IF NOT EXISTS(SELECT * FROM sys.indexes WHERE name = 'IX_Factura_Fecha_Categoria' AND object_id = OBJECT_ID('Gastos.Factura'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_Factura_Fecha_Categoria 
    ON Gastos.Factura(Fecha, IdCategoriaGasto) 
    INCLUDE (Importe); -- Include para evitar Key Lookup
    PRINT 'Index Factura (Fecha/Cat) creado.';
END

-- 2. Índices para Pagos (Búsquedas por Fecha y Unidad)
IF NOT EXISTS(SELECT * FROM sys.indexes WHERE name = 'IX_Pago_Fecha_Unidad' AND object_id = OBJECT_ID('Finanzas.Pago'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_Pago_Fecha_Unidad
    ON Finanzas.Pago(Fecha, IdUnidad)
    INCLUDE (Importe);
    PRINT 'Index Pago (Fecha/Unidad) creado.';
END

-- 3. Índices para Detalle Expensa (Búsquedas por Deuda)
IF NOT EXISTS(SELECT * FROM sys.indexes WHERE name = 'IX_DetalleExpensa_Deuda' AND object_id = OBJECT_ID('Finanzas.DetalleExpensaUnidad'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_DetalleExpensa_Deuda
    ON Finanzas.DetalleExpensaUnidad(Deuda DESC)
    INCLUDE (TotalPagar, IdUnidad);
    PRINT 'Index Detalle (Deuda) creado.';
END

PRINT 'OPTIMIZACIÓN FINALIZADA';
GO
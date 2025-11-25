-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Melgarejo, Francisco Sebastian - 45419275
-------------------------------------------------
-- VALIDACIÓN INTEGRAL DE DATOS
-- Verificamos integridad de datos.
-------------------------------------------------
USE Com2900G07;
GO

PRINT 'INICIO DE AUDITORÍA DE DATOS';

-------------------------------------------------
-- 1. ESQUEMA CORE (Consorcios y Unidades)
-------------------------------------------------
PRINT '--- 1. CORE: Consorcios y Unidades ---';

-- A. Consorcios
SELECT 'Core.Consorcio' AS Tabla, COUNT(*) AS Total_Registros FROM Core.Consorcio;
SELECT TOP 5 IdConsorcio, Nombre, Domicilio, CantUnidades, m2Totales FROM Core.Consorcio;

-- B. Unidades Funcionales (Agrupado por Consorcio)
SELECT C.Nombre AS Consorcio, COUNT(UF.IdUnidad) AS Cantidad_UF, SUM(UF.m2UnidadFuncional) as Total_M2
FROM Core.Consorcio C 
LEFT JOIN Core.UnidadFuncional UF ON C.IdConsorcio = UF.IdConsorcio
GROUP BY C.Nombre;

-- C. Adicionales (Cocheras y Bauleras)
SELECT TA.Tipo, COUNT(*) AS Cantidad_Total
FROM Core.UnidadAdicional UA
JOIN Core.TipoAdicional TA ON UA.IdTipoAdicional = TA.IdTipoAdicional
GROUP BY TA.Tipo;

-------------------------------------------------
-- 2. ESQUEMA PERSONAS (Datos y Relaciones)
-------------------------------------------------
PRINT ' ';
PRINT '--- 2. PERSONAS: Propietarios, Inquilinos y Relaciones ---';

-- A. Personas por Tipo
SELECT TP.Tipo, COUNT(*) AS Cantidad
FROM Personas.Persona P
JOIN Personas.TipoPersona TP ON P.IdTipoPersona = TP.IdTipoPersona
GROUP BY TP.Tipo;

-- B. Muestra de Personas (Verificar limpieza de DNI y CBU)
SELECT TOP 5 Nombre, Apellido, DNI, CBU_CVU, Email FROM Personas.Persona ORDER BY IdPersona DESC;

-- C. Validación de Relaciones (Personas sin Unidad vs Con Unidad)
SELECT 
    CASE WHEN PPU.IdUnidad IS NULL THEN 'Sin Asignar' ELSE 'Asignado a UF' END AS Estado_Asignacion,
    COUNT(DISTINCT P.IdPersona) AS Cantidad_Personas
FROM Personas.Persona P
LEFT JOIN Personas.PersonaPorUnidad PPU ON P.IdPersona = PPU.IdPersona
GROUP BY CASE WHEN PPU.IdUnidad IS NULL THEN 'Sin Asignar' ELSE 'Asignado a UF' END;

-------------------------------------------------
-- 3. ESQUEMA GASTOS (Proveedores, Categorías, Facturas)
-------------------------------------------------
PRINT ' ';
PRINT '--- 3. GASTOS: Facturación y Proveedores ---';

-- A. Maestros
SELECT 'Gastos.Proveedor' AS Tabla, COUNT(*) AS Cant FROM Gastos.Proveedor;
SELECT 'Gastos.CategoriaGasto' AS Tabla, COUNT(*) AS Cant FROM Gastos.CategoriaGasto;

-- B. Facturas por Categoría (Validación de importación JSON)
SELECT CG.Descripcion AS Categoria, COUNT(F.IdFactura) AS Cant_Facturas, SUM(F.Importe) AS Total_Gastado
FROM Gastos.Factura F
JOIN Gastos.CategoriaGasto CG ON F.IdCategoriaGasto = CG.IdCategoriaGasto
GROUP BY CG.Descripcion
ORDER BY Total_Gastado DESC;

-- C. Muestra de Facturas (Verificar Descripción con Detalle "Agua/Luz")
SELECT TOP 5 
    C.Nombre as Consorcio, 
    F.Fecha, 
    CG.Descripcion as Categoria, 
    F.Importe, 
    F.Descripcion
FROM Gastos.Factura F
JOIN Core.Expensa E ON F.IdExpensa = E.IdExpensa
JOIN Core.Consorcio C ON E.IdConsorcio = C.IdConsorcio
JOIN Gastos.CategoriaGasto CG ON F.IdCategoriaGasto = CG.IdCategoriaGasto
WHERE F.Descripcion LIKE '%SERVICIOS PUBLICOS%' -- Filtramos para ver el detalle interesante
ORDER BY F.IdFactura DESC;

-------------------------------------------------
-- 4. ESQUEMA FINANZAS (Pagos y Recaudación)
-------------------------------------------------
PRINT ' ';
PRINT '--- 4. FINANZAS: Pagos Bancarios ---';

-- A. Estado de Pagos (Asociados vs No Asociados)
SELECT Estado, COUNT(*) AS Cantidad_Pagos, SUM(Importe) AS Total_Recaudado
FROM Finanzas.Pago
GROUP BY Estado;

-- B. Muestra de Pagos No Asociados (Para investigar por qué fallaron)
IF EXISTS(SELECT 1 FROM Finanzas.Pago WHERE Estado = 'No Asociado')
BEGIN
    PRINT '   -> Muestra de Pagos NO ASOCIADOS (CBU no encontrado en Personas):';
    SELECT TOP 5 Fecha, CBU_CVU_Origen, Importe 
    FROM Finanzas.Pago 
    WHERE Estado = 'No Asociado';
END
ELSE
BEGIN
    PRINT 'Todos los pagos fueron asociados correctamente.';
END

PRINT 'FIN DE AUDITORÍA';
GO
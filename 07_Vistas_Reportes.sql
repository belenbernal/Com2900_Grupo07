-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Melgarejo, Francisco Sebastian - 45419275
-------------------------------------------------
-- Vistas para Exportación de CSV (Aceptación de Usuario)
-------------------------------------------------
USE Com2900G07;
GO

-------------------------------------------------
-- Cabecera, Gastos y Estado Financiero
-------------------------------------------------
CREATE OR ALTER VIEW Finanzas.v_ArchivoSalida_ResumenConsorcio AS
SELECT 
    -- 1. Encabezado
    C.Nombre AS Consorcio,
    C.Domicilio,
    FORMAT(E.FechaEmision, 'MM/yyyy') AS Periodo,
    E.FechaVencimiento,
    
    (SELECT ISNULL(SUM(Importe),0) FROM Gastos.Factura WHERE IdExpensa = E.IdExpensa AND EsExtraordinario = 0) AS Total_Gastos_Ordinarios,
    (SELECT ISNULL(SUM(Importe),0) FROM Gastos.Factura WHERE IdExpensa = E.IdExpensa AND EsExtraordinario = 1) AS Total_Gastos_Extraordinarios,
    
    ISNULL(SUM(D.TotalPagar), 0) AS Total_A_Recaudar_Mes,
    ISNULL(SUM(D.SaldoAnterior), 0) AS Total_Deuda_Anterior,
    
    -- Detalle de Gastos concatenado (para que entre en una linea de CSV resumen)
    STUFF((SELECT '; ' + F.Descripcion + ' ($' + CAST(F.Importe AS VARCHAR) + ')'
           FROM Gastos.Factura F 
           WHERE F.IdExpensa = E.IdExpensa
           FOR XML PATH('')), 1, 2, '') AS Detalle_Gastos_Listado

FROM Core.Expensa E
JOIN Core.Consorcio C ON E.IdConsorcio = C.IdConsorcio
JOIN Finanzas.DetalleExpensaUnidad D ON D.IdExpensa = E.IdExpensa
GROUP BY C.Nombre, C.Domicilio, E.IdExpensa, E.FechaEmision, E.FechaVencimiento;
GO

-------------------------------------------------
-- Estado de Cuentas y Prorrateo
-------------------------------------------------
CREATE OR ALTER VIEW Finanzas.v_ArchivoSalida_DetalleUnidades AS
SELECT 
    C.Nombre AS Consorcio,
    FORMAT(D.FechaEmision, 'MM/yyyy') AS Periodo,
    
    -- Datos de la Unidad
    UF.Piso + '-' + UF.Departamento AS Unidad,
    UF.Coeficiente AS Porcentaje_Prorrateo,
    ISNULL(P.Nombre + ' ' + P.Apellido, 'Sin Propietario') AS Propietario,
    
    -- Columnas Monetarias 
    D.SaldoAnterior,
    D.PagoRealizado AS Pagos_Recibidos,
    D.Deuda,
    D.InteresPorMora,
    D.ExpOrdinaria,
    D.ExpExtraordinaria,
    D.TotalPagar AS Total_A_Pagar,
    
    -- Adicionales (Información extra útil)
    CASE 
        WHEN EXISTS(SELECT 1 FROM Core.UnidadAdicional UA JOIN Core.TipoAdicional TA ON UA.IdTipoAdicional = TA.IdTipoAdicional WHERE UA.IdUnidad = UF.IdUnidad AND TA.Tipo = 'Cochera') THEN 'SI' 
        ELSE 'NO' 
    END AS Tiene_Cochera,
    CASE 
        WHEN EXISTS(SELECT 1 FROM Core.UnidadAdicional UA JOIN Core.TipoAdicional TA ON UA.IdTipoAdicional = TA.IdTipoAdicional WHERE UA.IdUnidad = UF.IdUnidad AND TA.Tipo = 'Baulera') THEN 'SI' 
        ELSE 'NO' 
    END AS Tiene_Baulera

FROM Finanzas.DetalleExpensaUnidad D
JOIN Core.Expensa E ON D.IdExpensa = E.IdExpensa
JOIN Core.Consorcio C ON E.IdConsorcio = C.IdConsorcio
JOIN Core.UnidadFuncional UF ON D.IdUnidad = UF.IdUnidad
-- Join para buscar al Propietario (IdTipoPersona = 1)
LEFT JOIN Personas.PersonaPorUnidad PPU ON UF.IdUnidad = PPU.IdUnidad
LEFT JOIN Personas.Persona P ON PPU.IdPersona = P.IdPersona AND P.IdTipoPersona = 1;
GO

-- Ver resultados 

SELECT TOP (1000) [Consorcio]
      ,[Domicilio]
      ,[Periodo]
      ,[FechaVencimiento]
      ,[Total_Gastos_Ordinarios]
      ,[Total_Gastos_Extraordinarios]
      ,[Total_A_Recaudar_Mes]
      ,[Total_Deuda_Anterior]
      ,[Detalle_Gastos_Listado]
  FROM [Com2900G07].[Finanzas].[v_ArchivoSalida_ResumenConsorcio]

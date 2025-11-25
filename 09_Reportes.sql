-- MATERIA: BASES DE DATOS APLICADA
-- GRUPO: 07
-- Integrantes:
-- Bernal, Ana Belen - 41713487
-- Melgarejo, Francisco Sebastian - 45419275
-------------------------------------------------
-- Reportes de Inteligencia de Negocio
-------------------------------------------------
USE Com2900G07;
GO

-------------------------------------------------
-- REPORTE 1: Flujo de Caja Semanal
-- Recaudación semanal, promedio y acumulado.
-------------------------------------------------
CREATE OR ALTER PROCEDURE Finanzas.sp_Reporte_FlujoCajaSemanal
    @FechaDesde DATE,
    @FechaHasta DATE,
    @IdConsorcio INT = NULL
AS
BEGIN
    SET NOCOUNT ON;

    SELECT 
        DATEPART(WEEK, P.Fecha) AS Semana,
        
        -- Cálculo de proporción (Ordinaria)
        CAST(SUM(
            P.Importe * (ISNULL(Ref.ExpOrdinaria, 1) / NULLIF(Ref.TotalPagar, 0))
        ) AS DECIMAL(18,2)) AS Recaudacion_Ordinaria,

        -- Cálculo de proporción (Extraordinaria)
        CAST(SUM(
            P.Importe * (ISNULL(Ref.ExpExtraordinaria, 0) / NULLIF(Ref.TotalPagar, 0))
        ) AS DECIMAL(18,2)) AS Recaudacion_Extraordinaria,

        CAST(AVG(SUM(P.Importe)) OVER () AS DECIMAL(18,2)) AS Promedio_Periodo,
        CAST(SUM(SUM(P.Importe)) OVER (ORDER BY DATEPART(WEEK, P.Fecha)) AS DECIMAL(18,2)) AS Acumulado_Progresivo

    FROM Finanzas.Pago P
    JOIN Core.UnidadFuncional UF ON P.IdUnidad = UF.IdUnidad
    -- Buscamos la referencia de expensa más reciente anterior al pago
    OUTER APPLY (
        SELECT TOP 1 D.ExpOrdinaria, D.ExpExtraordinaria, D.TotalPagar
        FROM Finanzas.DetalleExpensaUnidad D
        WHERE D.IdUnidad = P.IdUnidad 
        AND D.FechaEmision <= P.Fecha -- Expensa emitida antes o el mismo día del pago
        ORDER BY D.FechaEmision DESC
    ) Ref
    
    WHERE P.Fecha BETWEEN @FechaDesde AND @FechaHasta
    AND (@IdConsorcio IS NULL OR UF.IdConsorcio = @IdConsorcio)
    -- Solo incluimos pagos asociados a unidades (los "No Asociados" no tienen contra qué prorratear)
    AND P.IdUnidad IS NOT NULL
    
    GROUP BY DATEPART(WEEK, P.Fecha)
    ORDER BY Semana;
END
GO

-------------------------------------------------
-- REPORTE 2: Recaudación por Mes y Depto (Tabla Cruzada)
-------------------------------------------------
CREATE OR ALTER PROCEDURE Finanzas.sp_Reporte_RecaudacionMatriz
    @Anio INT,
    @IdConsorcio INT,
    @MinimoImporte DECIMAL(18,2) = 0 -- Filtro 3
AS
BEGIN
    SET NOCOUNT ON;

    SELECT * FROM (
        SELECT 
            UF.Piso + '-' + UF.Departamento AS Unidad,
            DATENAME(MONTH, P.Fecha) AS Mes,
            P.Importe
        FROM Finanzas.Pago P
        JOIN Core.UnidadFuncional UF ON P.IdUnidad = UF.IdUnidad
        WHERE YEAR(P.Fecha) = @Anio 
        AND UF.IdConsorcio = @IdConsorcio
        AND P.Importe > @MinimoImporte
    ) SourceTable
    PIVOT (
        SUM(Importe)
        FOR Mes IN ([January], [February], [March], [April], [May], [June], [July], [August], [September], [October], [November], [December])
    ) AS PivotTable;
END
GO

-------------------------------------------------
-- REPORTE 3: Recaudación Desagregada (Pivot Tipo Gasto)
-------------------------------------------------
CREATE OR ALTER PROCEDURE Finanzas.sp_Reporte_OrigenFondos
    @FechaDesde DATE,
    @FechaHasta DATE,
    @IdConsorcio INT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT 
        FORMAT(P.Fecha, 'MM-yyyy') as Periodo,
        SUM(CASE WHEN P.Estado = 'Asociado' THEN P.Importe ELSE 0 END) as Pagos_Identificados,
        SUM(CASE WHEN P.Estado = 'No Asociado' THEN P.Importe ELSE 0 END) as Pagos_Sin_Identificar
    FROM Finanzas.Pago P
    WHERE P.Fecha BETWEEN @FechaDesde AND @FechaHasta
    GROUP BY FORMAT(P.Fecha, 'MM-yyyy');
END
GO

-------------------------------------------------
-- REPORTE 4: Top 5 Meses (Ingresos vs Egresos)
-------------------------------------------------
CREATE OR ALTER PROCEDURE Finanzas.sp_Reporte_TopMeses
    @Anio INT,
    @IdConsorcio INT = NULL,
    @TipoReporte VARCHAR(10) = 'BOTH' -- 'ING', 'EGR', 'BOTH'
AS
BEGIN
    SET NOCOUNT ON;

    -- Top 5 Ingresos
    IF @TipoReporte IN ('ING', 'BOTH')
    BEGIN
        SELECT TOP 5 'MAYOR INGRESO' as Concepto, MONTH(Fecha) as Mes, SUM(Importe) as Total
        FROM Finanzas.Pago
        WHERE YEAR(Fecha) = @Anio
        GROUP BY MONTH(Fecha)
        ORDER BY Total DESC;
    END

    -- Top 5 Egresos
    IF @TipoReporte IN ('EGR', 'BOTH')
    BEGIN
        SELECT TOP 5 'MAYOR GASTO' as Concepto, MONTH(F.Fecha) as Mes, SUM(F.Importe) as Total
        FROM Gastos.Factura F
        JOIN Core.Expensa E ON F.IdExpensa = E.IdExpensa
        WHERE YEAR(F.Fecha) = @Anio
        AND (@IdConsorcio IS NULL OR E.IdConsorcio = @IdConsorcio)
        GROUP BY MONTH(F.Fecha)
        ORDER BY Total DESC;
    END
END
GO

-------------------------------------------------
-- REPORTE 5: Top Morosos (XML)
-- Top 3 propietarios con deuda. SALIDA XML.
-------------------------------------------------
CREATE OR ALTER PROCEDURE Finanzas.sp_Reporte_MorososXML
    @IdConsorcio INT,
    @MontoMinimoDeuda DECIMAL(18,2) = 0,
    @SoloPropietarios BIT = 1
AS
BEGIN
    SET NOCOUNT ON;

    SELECT TOP 3
        P.Nombre + ' ' + P.Apellido AS "@NombreCompleto",
        P.DNI AS "@DNI",
        P.Email AS "Contacto/Email",
        P.Telefono AS "Contacto/Telefono",
        SUM(D.Deuda) AS "DeudaTotal",
        C.Nombre AS "ConsorcioOrigen"
    FROM Finanzas.DetalleExpensaUnidad D
    JOIN Core.UnidadFuncional UF ON D.IdUnidad = UF.IdUnidad
    JOIN Core.Consorcio C ON UF.IdConsorcio = C.IdConsorcio
    JOIN Personas.PersonaPorUnidad PPU ON UF.IdUnidad = PPU.IdUnidad
    JOIN Personas.Persona P ON PPU.IdPersona = P.IdPersona
    WHERE C.IdConsorcio = @IdConsorcio
    AND D.Deuda > @MontoMinimoDeuda
    AND (@SoloPropietarios = 0 OR P.IdTipoPersona = 1) -- 1=Propietario
    GROUP BY P.Nombre, P.Apellido, P.DNI, P.Email, P.Telefono, C.Nombre
    ORDER BY SUM(D.Deuda) DESC
    FOR XML PATH('Moroso'), ROOT('ListaMorosos');
END
GO

-------------------------------------------------
-- REPORTE 6: Análisis de Pagos (XML)
-- Días entre pagos. SALIDA XML.
-------------------------------------------------
CREATE OR ALTER PROCEDURE Finanzas.sp_Reporte_ComportamientoPagoXML
    @IdConsorcio INT,
    @FechaDesde DATE,
    @FechaHasta DATE
AS
BEGIN
    SET NOCOUNT ON;

    SELECT 
        UF.Piso + '-' + UF.Departamento AS "@Unidad",
        P.Fecha AS "@FechaPago",
        P.Importe AS "@Monto",
        -- Funcion LAG para calcular diferencia con pago anterior
        DATEDIFF(DAY, LAG(P.Fecha) OVER (PARTITION BY UF.IdUnidad ORDER BY P.Fecha), P.Fecha) AS "@DiasDesdeUltimoPago"
    FROM Finanzas.Pago P
    JOIN Core.UnidadFuncional UF ON P.IdUnidad = UF.IdUnidad
    WHERE UF.IdConsorcio = @IdConsorcio
    AND P.Fecha BETWEEN @FechaDesde AND @FechaHasta
    ORDER BY UF.IdUnidad, P.Fecha
    FOR XML PATH('Pago'), ROOT('HistorialPagos');
END
GO

-- Ejecución
EXEC Finanzas.sp_Reporte_FlujoCajaSemanal '2025-01-01', '2025-12-31', NULL;
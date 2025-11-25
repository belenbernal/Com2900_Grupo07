-------------------------------------------------
-- SCRIPT 06: Lógica de Liquidación y Ejecución
-- Este script llena la tabla Finanzas.DetalleExpensaUnidad
-------------------------------------------------
USE Com2900G07;
GO

-------------------------------------------------
-- 1. CREACIÓN DEL SP DE LIQUIDACIÓN
-------------------------------------------------
CREATE OR ALTER PROCEDURE Finanzas.sp_Generar_Liquidacion_Expensas
    @IdConsorcio INT,
    @Anio INT,
    @Mes INT
AS
BEGIN
    SET NOCOUNT ON;

    -- A. Obtener ID de la Expensa para ese periodo
    DECLARE @IdExpensa INT;
    SELECT @IdExpensa = IdExpensa 
    FROM Core.Expensa 
    WHERE IdConsorcio = @IdConsorcio 
    AND YEAR(FechaEmision) = @Anio 
    AND MONTH(FechaEmision) = @Mes;

    -- Si no existe expensa para ese mes (ej: no había datos en el JSON), salimos.
    IF @IdExpensa IS NULL RETURN;

    -- B. Calcular la bolsa total de gastos del mes
    DECLARE @TotalOrdinario DECIMAL(18,2) = 0;
    DECLARE @TotalExtraordinario DECIMAL(18,2) = 0;

    SELECT @TotalOrdinario = ISNULL(SUM(Importe), 0) 
    FROM Gastos.Factura 
    WHERE IdExpensa = @IdExpensa AND EsExtraordinario = 0;

    SELECT @TotalExtraordinario = ISNULL(SUM(Importe), 0) 
    FROM Gastos.Factura 
    WHERE IdExpensa = @IdExpensa AND EsExtraordinario = 1;

    -- C. Limpiar liquidación previa si existiera (para re-calcular)
    DELETE FROM Finanzas.DetalleExpensaUnidad WHERE IdExpensa = @IdExpensa;

    -- D. Prorratear y llenar el Detalle por Unidad
    INSERT INTO Finanzas.DetalleExpensaUnidad (
        IdExpensa, IdUnidad, 
        SaldoAnterior, PagoRealizado, Deuda, InteresPorMora,
        ExpOrdinaria, ExpExtraordinaria, TotalPagar, 
        FechaEmision
    )
    SELECT 
        @IdExpensa,
        UF.IdUnidad,
        0, -- Saldo Anterior (Simulado en 0)
        0, -- Pagos (Se cruzan después)
        0, -- Deuda
        0, -- Interés
        -- Cálculo: (GastoTotal * Coeficiente) / 100
        (@TotalOrdinario * UF.Coeficiente) / 100, 
        (@TotalExtraordinario * UF.Coeficiente) / 100,
        0, -- Total (se suma abajo)
        GETDATE()
    FROM Core.UnidadFuncional UF
    WHERE UF.IdConsorcio = @IdConsorcio;

    -- E. Calcular columna TotalPagar final
    UPDATE Finanzas.DetalleExpensaUnidad
    SET TotalPagar = (ExpOrdinaria + ExpExtraordinaria + SaldoAnterior + Deuda + InteresPorMora) - PagoRealizado
    WHERE IdExpensa = @IdExpensa;

    PRINT '-> Liquidación generada: Consorcio ' + CAST(@IdConsorcio AS VARCHAR) + ' - Periodo ' + CAST(@Mes AS VARCHAR) + '/' + CAST(@Anio AS VARCHAR);
END
GO

-------------------------------------------------
-- 2. EJECUCIÓN MASIVA (Calcular todo lo importado)
-------------------------------------------------
PRINT '>>> INICIANDO CÁLCULO DE EXPENSAS (PRORRATEO) <<<';

DECLARE @IdC INT;
DECLARE @AnioActual INT = YEAR(GETDATE()); -- Usamos el año actual que usó la importación

-- Cursor para recorrer todos los consorcios
DECLARE cur CURSOR FOR SELECT IdConsorcio FROM Core.Consorcio;

OPEN cur;
FETCH NEXT FROM cur INTO @IdC;

WHILE @@FETCH_STATUS = 0
BEGIN
    -- Generamos liquidación para los meses que venían en el JSON (Abril, Mayo, Junio)
    EXEC Finanzas.sp_Generar_Liquidacion_Expensas @IdConsorcio = @IdC, @Anio = @AnioActual, @Mes = 4;
    EXEC Finanzas.sp_Generar_Liquidacion_Expensas @IdConsorcio = @IdC, @Anio = @AnioActual, @Mes = 5;
    EXEC Finanzas.sp_Generar_Liquidacion_Expensas @IdConsorcio = @IdC, @Anio = @AnioActual, @Mes = 6;
    
    FETCH NEXT FROM cur INTO @IdC;
END

CLOSE cur;
DEALLOCATE cur;

PRINT '>>> CÁLCULO FINALIZADO <<<';
GO

-------------------------------------------------
-- 3. VERIFICACIÓN FINAL
-------------------------------------------------
SELECT 'Registros Creados' AS Verificacion, COUNT(*) AS Cantidad 
FROM Finanzas.DetalleExpensaUnidad;

-- Muestra 500 boletas generadas
SELECT TOP 500
    C.Nombre AS Consorcio,
    UF.Piso + '-' + UF.Departamento AS Unidad,
    D.ExpOrdinaria,
    D.ExpExtraordinaria,
    D.TotalPagar
FROM Finanzas.DetalleExpensaUnidad D
JOIN Core.Expensa E ON D.IdExpensa = E.IdExpensa
JOIN Core.Consorcio C ON E.IdConsorcio = C.IdConsorcio
JOIN Core.UnidadFuncional UF ON D.IdUnidad = UF.IdUnidad
ORDER BY D.IdDetalleExpensaUnidad DESC;
GO
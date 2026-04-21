-- phpMyAdmin SQL Dump
-- version 5.2.2
-- https://www.phpmyadmin.net/
--
-- Servidor: 127.0.0.1:3306
-- Tiempo de generación: 21-04-2026 a las 23:00:37
-- Versión del servidor: 11.8.6-MariaDB-log
-- Versión de PHP: 7.2.34

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Base de datos: `u647025124_Peje_Tickets`
--

DELIMITER $$
--
-- Procedimientos
--
CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `actualizarPerfil` (IN `p_id` INT, IN `p_nombre` VARCHAR(100), IN `p_email` VARCHAR(150), IN `p_password` VARCHAR(255))   BEGIN
    UPDATE Usuarios SET nombre = p_nombre, email = p_email, password = p_password WHERE id = p_id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `administrarBoletos` (IN `p_evento_id` INT)   BEGIN
    SELECT * FROM Boletos WHERE evento_id = p_evento_id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `agregarBoleto` (IN `p_usuario_id` INT, IN `p_boleto_id` INT)   BEGIN
    UPDATE Carritos 
    SET items = JSON_ARRAY_APPEND(items, '$', p_boleto_id)
    WHERE usuario_id = p_usuario_id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `cancelarBoleto` (IN `p_boleto_id` INT)   BEGIN
    UPDATE Boletos SET estado = 'Cancelado' WHERE id = p_boleto_id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `crearEvento` (IN `p_titulo` VARCHAR(200), IN `p_fecha` DATETIME, IN `p_ubicacion` VARCHAR(255), IN `p_capacidad` INT, IN `p_descripcion` TEXT, IN `p_categoria` VARCHAR(100), IN `p_org_id` INT, IN `p_url` VARCHAR(255))   BEGIN
    INSERT INTO Eventos (titulo, fecha, ubicacion, capacidad, descripcion, categoria, estado, organizador_id, url)
    VALUES (p_titulo, p_fecha, p_ubicacion, p_capacidad, p_descripcion, p_categoria, 'Activo', p_org_id, p_url);
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `crearUsuario` (IN `p_nombre` VARCHAR(100), IN `p_email` VARCHAR(150), IN `p_password` VARCHAR(255), IN `p_tipo` ENUM('Cliente','Administrador','Organizador'))   BEGIN
    DECLARE v_usuario_id INT;
    
    -- Manejador de errores: si algo falla, deshace los cambios (Rollback)
    DECLARE EXIT HANDLER FOR SQLEXCEPTION 
    BEGIN
        ROLLBACK;
    END;

    START TRANSACTION;

    -- 1. Insertar el usuario en la tabla principal
    INSERT INTO Usuarios (nombre, email, password, tipo)
    VALUES (p_nombre, p_email, p_password, p_tipo);
    
    -- Obtenemos el ID que se acaba de generar
    SET v_usuario_id = LAST_INSERT_ID();
    
    -- 2. Según el tipo de usuario, lo vinculamos a su tabla de rol
    IF p_tipo = 'Administrador' THEN
        INSERT INTO Administradores (usuario_id) VALUES (v_usuario_id);
    ELSEIF p_tipo = 'Organizador' THEN
        INSERT INTO Organizadores (usuario_id) VALUES (v_usuario_id);
    END IF;
    
    -- 3. Le creamos un carrito vacío automáticamente
    INSERT INTO Carritos (usuario_id, items) VALUES (v_usuario_id, '[]');

    COMMIT;

    -- Retornamos el ID del usuario creado por si la aplicación lo necesita
    SELECT v_usuario_id AS id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `editarEvento` (IN `p_id` INT, IN `p_titulo` VARCHAR(200), IN `p_fecha` DATETIME, IN `p_ubicacion` VARCHAR(255), IN `p_capacidad` INT, IN `p_descripcion` TEXT, IN `p_categoria` VARCHAR(100), IN `p_url` VARCHAR(255))   BEGIN
    UPDATE Eventos
    SET titulo = p_titulo,
        fecha = p_fecha,
        ubicacion = p_ubicacion,
        capacidad = p_capacidad,
        descripcion = p_descripcion,
        categoria = p_categoria,
        url = p_url
    WHERE id = p_id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `eliminarEvento` (IN `p_id` INT)   BEGIN
    DELETE FROM Eventos WHERE id = p_id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `enviarNotificacion` (IN `p_usuario_id` INT, IN `p_mensaje` TEXT)   BEGIN
    INSERT INTO Notificaciones (usuario_id, mensaje, fechaEnvio, estado)
    VALUES (p_usuario_id, p_mensaje, NOW(), 'Pendiente');
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `generarBoletos` (IN `p_evento_id` INT, IN `p_precio` DECIMAL(10,2))   BEGIN
    DECLARE i INT DEFAULT 1;
    DECLARE v_capacidad INT;
    DECLARE v_existentes INT;

    -- Manejo de errores: si algo falla, deshace los cambios
    DECLARE EXIT HANDLER FOR SQLEXCEPTION 
    BEGIN
        ROLLBACK;
    END;

    SELECT capacidad INTO v_capacidad FROM Eventos WHERE id = p_evento_id;

    -- 🔥 NUEVO: contar boletos existentes
    SELECT COUNT(*) INTO v_existentes 
    FROM Boletos 
    WHERE evento_id = p_evento_id;
    
    -- 🔥 CAMBIO AQUÍ (solo esta línea lógica)
    IF v_capacidad IS NOT NULL AND v_capacidad > v_existentes THEN
        START TRANSACTION; -- Iniciamos la operación atómica
        
        -- 🔥 generar solo los faltantes
        WHILE i <= (v_capacidad - v_existentes) DO
            INSERT INTO Boletos (codigoQR, estado, precio, fechaEmision, evento_id)
            VALUES (UUID(), 'Disponible', p_precio, CURDATE(), p_evento_id);
            SET i = i + 1;
        END WHILE;
        
        COMMIT; -- Guardamos todo solo si el bucle terminó bien
    END IF;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `generarReportPagos` ()   BEGIN
    SELECT * FROM Pagos WHERE estado = 'Completado';
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `generarReportVentas` ()   BEGIN
    SELECT 
        e.titulo AS Evento, 
        COUNT(b.id) AS Boletos_Vendidos, 
        SUM(b.precio) AS Total_Recaudado
    FROM Eventos e
    INNER JOIN Boletos b ON e.id = b.evento_id
    WHERE b.estado = 'Vendido'
    GROUP BY e.id, e.titulo;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `gestionarUsuarios` ()   BEGIN
    SELECT id, nombre, email, tipo FROM Usuarios;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `login` (IN `p_email` VARCHAR(150), IN `p_password` VARCHAR(255))   BEGIN
    SELECT * FROM Usuarios WHERE email = p_email AND password = p_password;

    IF EXISTS (
        SELECT 1 FROM Usuarios 
        WHERE email = p_email AND password = p_password
    ) THEN
        UPDATE Usuarios 
        SET ultimoLogin = NOW() 
        WHERE email = p_email;
    END IF;

END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `logout` (IN `p_id` INT)   BEGIN
    UPDATE Usuarios SET ultimoLogin = NOW() WHERE id = p_id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `marcarUsado` (IN `p_id` INT)   BEGIN
    UPDATE Boletos SET estado = 'Usado' WHERE id = p_id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `obtenerBoletosConAsientosAsignados` ()   BEGIN
    SELECT 
        b.id,
        e.titulo AS nombre_evento,
        b.codigoQR,
        b.asiento,
        b.estado,
        b.precio
    FROM Boletos b
    INNER JOIN Eventos e ON b.evento_id = e.id
    WHERE b.asiento IS NOT NULL 
      AND b.asiento <> '0' 
      AND TRIM(b.asiento) <> ''
    ORDER BY e.titulo ASC;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `obtenerBoletosValidosPorEvento` ()   BEGIN
    SELECT 
        e.id AS evento_id,
        e.titulo AS nombre_evento,

        COUNT(
            CASE 
                WHEN b.estado = 'Vendido'
                AND b.asiento IS NOT NULL
                AND b.asiento <> '0'
                AND TRIM(b.asiento) <> ''
                THEN 1
            END
        ) AS boletos_validos

    FROM Eventos e
    LEFT JOIN Boletos b ON b.evento_id = e.id
    GROUP BY e.id, e.titulo
    ORDER BY e.titulo ASC;

END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `obtenerDetalles` (IN `p_evento_id` INT)   BEGIN
    SELECT * FROM Eventos WHERE id = p_evento_id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `obtenerPrecioBoletosEventos` ()   BEGIN
    SELECT 
        e.id AS evento_id,
        e.titulo AS nombre_evento,
        COALESCE(MAX(b.precio), 0) AS precio_actual
    FROM Eventos e
    LEFT JOIN Boletos b ON b.evento_id = e.id
    GROUP BY e.id, e.titulo
    ORDER BY e.titulo ASC;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `obtener_datos_grafica_boletos_cantidad` ()   BEGIN
    SELECT 
        CASE MONTH(fechaEmision)
            WHEN 1 THEN 'Ene'
            WHEN 2 THEN 'Feb'
            WHEN 3 THEN 'Mar'
            WHEN 4 THEN 'Abr'
            WHEN 5 THEN 'May'
            WHEN 6 THEN 'Jun'
            WHEN 7 THEN 'Jul'
            WHEN 8 THEN 'Ago'
            WHEN 9 THEN 'Sep'
            WHEN 10 THEN 'Oct'
            WHEN 11 THEN 'Nov'
            WHEN 12 THEN 'Dic'
        END AS mes,
        COUNT(*) AS valor
    FROM Boletos
    WHERE estado = 'Vendido'
    GROUP BY MONTH(fechaEmision)
    ORDER BY MONTH(fechaEmision);
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `procesar_pago_completo` (IN `p_usuario_id` INT, IN `p_evento_id` INT, IN `p_cantidad` INT, IN `p_metodo_pago` VARCHAR(50))   BEGIN
    DECLARE v_precio DECIMAL(10,2);
    DECLARE v_total DECIMAL(10,2);
    DECLARE v_idOrden INT;
    DECLARE v_boletos_disponibles INT;
    DECLARE v_rol VARCHAR(50);
    DECLARE v_referencia VARCHAR(255);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SELECT 'ERROR EN EL PROCESO DE PAGO' AS mensaje;
    END;

    START TRANSACTION;

    -- 🔐 VALIDAR USUARIO (SIN CAMBIOS PARA EVITAR ERRORES)
    SELECT tipo INTO v_rol
    FROM Usuarios
    WHERE id = p_usuario_id
    LIMIT 1;

    IF v_rol IS NULL THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Usuario no existe';
    END IF;

    IF LOWER(v_rol) <> 'cliente' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Solo los clientes pueden realizar compras';
    END IF;

    -- 1. BOLETOS DISPONIBLES
    SELECT COUNT(*) INTO v_boletos_disponibles
    FROM Boletos
    WHERE evento_id = p_evento_id
    AND estado = 'Disponible';

    IF v_boletos_disponibles < p_cantidad THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'No hay suficientes boletos disponibles';
    END IF;

    -- 2. PRECIO
    SELECT precio INTO v_precio
    FROM Boletos
    WHERE evento_id = p_evento_id
    LIMIT 1;

    -- 3. TOTAL
    SET v_total = v_precio * p_cantidad;

    -- 4. ORDEN
    INSERT INTO Ordenes (total, fecha, usuario_id, estado)
    VALUES (v_total, NOW(), p_usuario_id, 'Pagado');

    SET v_idOrden = LAST_INSERT_ID();

    -- 🧠 5. REFERENCIA SIMPLE (SIN DEPENDER DE nombre)
    SET v_referencia = CONCAT(
        'TX-', p_usuario_id, '-', p_evento_id, '-', v_idOrden, '-', DATE_FORMAT(NOW(), '%Y%m%d%H%i%s')
    );

    -- 6. PAGO
    INSERT INTO Pagos (
        orden_id,
        metodo,
        estado,
        monto,
        referenciaTransaccion,
        fechaPago
    )
    VALUES (
        v_idOrden,
        p_metodo_pago,
        'Completado',
        v_total,
        v_referencia,
        NOW()
    );

    -- 7. BOLETOS
    UPDATE Boletos
    SET estado = 'Vendido',
        orden_id = v_idOrden
    WHERE evento_id = p_evento_id
    AND estado = 'Disponible'
    LIMIT p_cantidad;

    COMMIT;

    SELECT 
        v_idOrden AS id_orden,
        v_total AS total_pagado,
        p_cantidad AS boletos_comprados,
        v_referencia AS referencia_transaccion,
        'PAGO COMPLETADO' AS mensaje;

END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `registrarEntrega` (IN `p_id` INT)   BEGIN
    UPDATE Notificaciones SET estado = 'Entregado' WHERE id = p_id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `supervisarEventos` ()   BEGIN
    SELECT 
        e.*,
        COUNT(b.id) AS boletos_generados
    FROM Eventos e
    LEFT JOIN Boletos b ON e.id = b.evento_id
    GROUP BY e.id;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `validarQR` (IN `p_codigoQR` VARCHAR(255))   BEGIN
    SELECT 
        B.id AS boleto_id, 
        B.estado AS estado_boleto, 
        B.asiento, 
        B.fechaEmision,
        B.evento_id, 
        E.titulo AS nombre_evento,
        E.fecha AS fecha_evento,
        E.ubicacion
    FROM Boletos B
    INNER JOIN Eventos E ON B.evento_id = E.id
    WHERE B.codigoQR = p_codigoQR;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `ver_todas_las_ordenes` ()   BEGIN
    SELECT 
        id,
        total,
        fecha,
        usuario_id,
        estado
    FROM Ordenes;
END$$

CREATE DEFINER=`u647025124_Peje`@`127.0.0.1` PROCEDURE `ver_todos_los_pagos` ()   BEGIN
    SELECT 
        id,
        orden_id,
        metodo,
        estado,
        monto,
        referenciaTransaccion,
        fechaPago
    FROM Pagos;
END$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `Administradores`
--

CREATE TABLE `Administradores` (
  `usuario_id` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Volcado de datos para la tabla `Administradores`
--

INSERT INTO `Administradores` (`usuario_id`) VALUES
(1);

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `Boletos`
--

CREATE TABLE `Boletos` (
  `id` int(11) NOT NULL,
  `codigoQR` varchar(255) DEFAULT NULL,
  `estado` varchar(50) DEFAULT NULL,
  `precio` decimal(10,2) DEFAULT NULL,
  `fechaEmision` date DEFAULT NULL,
  `asiento` varchar(50) DEFAULT NULL,
  `evento_id` int(11) DEFAULT NULL,
  `orden_id` int(11) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Volcado de datos para la tabla `Boletos`
--

INSERT INTO `Boletos` (`id`, `codigoQR`, `estado`, `precio`, `fechaEmision`, `asiento`, `evento_id`, `orden_id`) VALUES
(1422, '5fe8efdb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1423, '5fe8f2bf-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1424, '5fe8f3cb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1425, '5fe8f45a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1426, '5fe8f4df-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1427, '5fe8f55c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1428, '5fe8f5db-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1429, '5fe8f656-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1430, '5fe8f6d8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1431, '5fe8f753-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1432, '5fe8f7c9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1433, '5fe8f84f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1434, '5fe8f8ce-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1435, '5fe8f94e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1436, '5fe8f9c8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1437, '5fe8fa45-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1438, '5fe8fabd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1439, '5fe8fb35-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1440, '5fe8fbae-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1441, '5fe8fc2b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1442, '5fe8fca5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1443, '5fe8fd28-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1444, '5fe8fda4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1445, '5fe8fe1f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1446, '5fe8fe92-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1447, '5fe8ff15-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1448, '5fe8ff8f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1449, '5fe9000a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1450, '5fe90088-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1451, '5fe90108-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1452, '5fe90180-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1453, '5fe901fa-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1454, '5fe90280-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1455, '5fe902f8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1456, '5fe90370-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1457, '5fe903e5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1458, '5fe90465-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1459, '5fe904da-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1460, '5fe90556-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1461, '5fe905d0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1462, '5fe9064d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1463, '5fe906cd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1464, '5fe90743-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1465, '5fe907ba-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1466, '5fe90838-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1467, '5fe908b6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1468, '5fe90952-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1469, '5fe909d2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1470, '5fe90a47-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1471, '5fe90abe-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1472, '5fe90b3f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1473, '5fe90bc3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1474, '5fe90c3c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1475, '5fe90cbe-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1476, '5fe90d34-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1477, '5fe90dad-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1478, '5fe90e2b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1479, '5fe90ea2-3ced-11f1-8a19-ee52d01e255d', 'Vendido', 100.00, '2026-04-20', 'Asiento 58', 18, 29),
(1480, '5fe90f1e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 100.00, '2026-04-20', NULL, 18, NULL),
(1481, '5fe90f96-3ced-11f1-8a19-ee52d01e255d', 'Vendido', 100.00, '2026-04-20', 'Asiento 60', 18, 30),
(1482, '5fe91054-3ced-11f1-8a19-ee52d01e255d', 'Vendido', 100.00, '2026-04-20', 'Asiento 61', 18, 22),
(1483, '9609886b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1484, '96098a31-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1485, '96098aae-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1486, '96098b16-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1487, '96098b6f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1488, '96098bc3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1489, '96098c17-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1490, '96098c68-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1491, '96098d0f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1492, '96098d61-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1493, '96098db1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1494, '96098e09-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1495, '96098e5d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1496, '96098eb2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1497, '96098f08-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1498, '96098f5c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1499, '96099710-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1500, '96099783-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1501, '960997f4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1502, '96099872-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1503, '960998c9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1504, '9609991e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1505, '96099971-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1506, '960999c4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1507, '96099a14-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1508, '96099a68-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1509, '96099ab9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1510, '96099b0d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1511, '96099b5a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1512, '96099bad-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1513, '96099bfb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1514, '96099c4b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1515, '96099c9a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1516, '96099ce9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1517, '96099d3a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1518, '96099d8a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1519, '96099dd7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1520, '96099e26-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1521, '96099e77-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1522, '96099ec5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1523, '96099f12-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1524, '96099f5f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1525, '96099fae-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1526, '9609a001-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1527, '9609a057-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1528, '9609a0a7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1529, '9609a0f5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1530, '9609a145-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1531, '9609a192-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1532, '9609a1e5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1533, '9609a233-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1534, '9609a286-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1535, '9609a2d4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1536, '9609a323-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1537, '9609a370-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1538, '9609a3c0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1539, '9609a40f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1540, '9609a461-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1541, '9609a4b0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1542, '9609a4fd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1543, '9609a54a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1544, '9609a598-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1545, '9609a5e5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1546, '9609a639-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1547, '9609a689-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1548, '9609a6d9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1549, '9609a725-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1550, '9609a773-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1551, '9609a7c1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1552, '9609a80f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1553, '9609a85c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1554, '9609a8ab-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1555, '9609a8fa-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1556, '9609a94b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1557, '9609a99e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1558, '9609aa09-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1559, '9609aa88-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1560, '9609ab02-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1561, '9609ab6a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1562, '9609abba-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1563, '9609ac0a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1564, '9609ac5d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1565, '9609acae-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1566, '9609acfe-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1567, '9609ad4c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1568, '9609ad99-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1569, '9609ade7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1570, '9609ae34-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1571, '9609ae81-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1572, '9609aece-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1573, '9609af1a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1574, '9609af6c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1575, '9609afba-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1576, '9609b007-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1577, '9609b055-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1578, '9609b0cd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1579, '9609b137-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1580, '9609b188-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1581, '9609b1d6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1582, '9609b224-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1583, '9609b270-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1584, '9609b2c0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1585, '9609b30e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1586, '9609b35f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1587, '9609b3ae-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1588, '9609b3fb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1589, '9609b448-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1590, '9609b4b1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1591, '9609b522-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1592, '9609b572-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1593, '9609b5c1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1594, '9609b612-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1595, '9609b65d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1596, '9609b6aa-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1597, '9609b6f6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1598, '9609b746-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1599, '9609b7ab-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1600, '9609b82a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1601, '9609b884-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1602, '9609b910-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1603, '9609b97d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1604, '9609b9f2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1605, '9609bdda-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1606, '9609be40-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1607, '9609be98-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1608, '9609beef-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1609, '9609bf40-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1610, '9609bf8f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1611, '9609bfde-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1612, '9609c02f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1613, '9609c083-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1614, '9609c0d6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1615, '9609c124-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1616, '9609c175-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1617, '9609c1c6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1618, '9609c215-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1619, '9609c263-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1620, '9609c2b3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1621, '9609c308-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1622, '9609c358-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1623, '9609c3aa-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1624, '9609c3fa-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1625, '9609c44b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1626, '9609c49a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1627, '9609c4e7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1628, '9609c535-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1629, '9609c583-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1630, '9609c5d2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1631, '9609c620-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1632, '9609c66e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1633, '9609c6bd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1634, '9609c70e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1635, '9609c760-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1636, '9609c7b1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1637, '9609c7fe-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1638, '9609c84c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1639, '9609c89e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1640, '9609c8ed-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1641, '9609c93b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1642, '9609c989-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1643, '9609c9d8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1644, '9609ca29-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1645, '9609ca78-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1646, '9609cac7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1647, '9609cb17-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1648, '9609cb66-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1649, '9609cbb7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1650, '9609cc08-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1651, '9609cc58-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1652, '9609cca6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1653, '9609ccf5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1654, '9609cd47-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1655, '9609cd98-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1656, '9609cde6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1657, '9609ce34-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1658, '9609ce84-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1659, '9609ced2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1660, '9609cf24-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1661, '9609cf74-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1662, '9609cfc5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1663, '9609d013-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1664, '9609d062-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1665, '9609d0af-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1666, '9609d0ff-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1667, '9609d14e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1668, '9609d19d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1669, '9609d1ed-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1670, '9609d23e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1671, '9609d28e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1672, '9609d2e0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1673, '9609d32f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1674, '9609d381-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1675, '9609d3d2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1676, '9609d41e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1677, '9609d46d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1678, '9609d4bd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1679, '9609d50a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1680, '9609d559-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1681, '9609d5a8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 200.00, '2026-04-20', NULL, 19, NULL),
(1682, '9609d5f6-3ced-11f1-8a19-ee52d01e255d', 'Vendido', 200.00, '2026-04-20', 'Asiento 200', 19, 23),
(1683, '970469cc-3ced-11f1-8a19-ee52d01e255d', 'Vendido', 80.00, '2026-04-20', 'Asiento 1', 20, 25),
(1684, '97046dd9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1685, '97046ea7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1686, '97046f37-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1687, '97046fb5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1688, '97047036-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1689, '970470b4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1690, '97047139-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1691, '970471b6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1692, '97047236-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1693, '970472af-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1694, '97047332-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1695, '970473b2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1696, '970478c7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1697, '97047967-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1698, '970479e9-3ced-11f1-8a19-ee52d01e255d', 'Vendido', 80.00, '2026-04-20', 'Asiento 16', 20, 24),
(1699, '97047a6a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1700, '97047ae6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1701, '97047b5e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1702, '97047bdf-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1703, '97047c5d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1704, '97047cdb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1705, '97047d59-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1706, '97047de1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1707, '97047e6b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1708, '97047ee6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1709, '97047f6b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1710, '97047fe9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1711, '97048062-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1712, '970480e2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1713, '97048160-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1714, '9704821f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1715, '970482a9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1716, '9704832a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1717, '970483a9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1718, '9704842c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1719, '97048c7a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1720, '97048d4f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1721, '97048dd2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1722, '97048e51-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1723, '97048ed4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1724, '97048f56-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1725, '97048fd9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1726, '9704905d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1727, '970490d9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1728, '97049158-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1729, '970491da-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1730, '97049258-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1731, '970492d5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1732, '97049354-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1733, '97049429-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1734, '970494bc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1735, '9704953d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1736, '970495c0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1737, '97049643-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1738, '970496c2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1739, '97049744-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1740, '970497c4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1741, '97049843-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1742, '970498c7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1743, '97049940-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1744, '970499c1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1745, '97049a3e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1746, '97049ab7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1747, '97049b2e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1748, '97049ba9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1749, '97049c24-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1750, '97049c9f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1751, '97049d15-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1752, '97049d8e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1753, '97049dff-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1754, '97049e75-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1755, '97049eec-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1756, '97049f65-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1757, '97049fdb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1758, '9704a052-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1759, '9704a0cb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1760, '9704a145-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1761, '9704a1ba-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1762, '9704a234-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1763, '9704a2ab-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1764, '9704a321-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1765, '9704a996-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1766, '9704aa34-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1767, '9704aab6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1768, '9704ab34-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1769, '9704abaf-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1770, '9704ac2c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1771, '9704aca5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1772, '9704ad1e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1773, '9704ad97-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1774, '9704ae10-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1775, '9704ae88-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1776, '9704af08-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1777, '9704af81-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1778, '9704aff9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1779, '9704b071-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1780, '9704b0e5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1781, '9704b15a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1782, '9704b1cd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1783, '9704b24e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1784, '9704b2c3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1785, '9704b339-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1786, '9704b3af-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1787, '9704b428-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1788, '9704b4a2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1789, '9704b519-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1790, '9704b594-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1791, '9704b60c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1792, '9704b684-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1793, '9704b6fe-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1794, '9704b779-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1795, '9704b7f2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1796, '9704b86a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1797, '9704b8e0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1798, '9704b957-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1799, '9704b9cf-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1800, '9704ba45-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1801, '9704baf7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1802, '9704bb72-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1803, '9704bbef-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1804, '9704bc74-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1805, '9704bce9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1806, '9704bd62-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1807, '9704bdda-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1808, '9704be51-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1809, '9704bec7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1810, '9704bf3c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1811, '9704bfb2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1812, '9704c02f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1813, '9704c0aa-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1814, '9704c124-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1815, '9704c19f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1816, '9704c21a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1817, '9704c296-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1818, '9704c311-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1819, '9704c38a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1820, '9704c404-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1821, '9704c47c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1822, '9704c4f7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1823, '9704c576-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1824, '9704c5f1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1825, '9704c66c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1826, '9704c6e4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1827, '9704c763-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1828, '9704c7e5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1829, '9704c85e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1830, '9704c8d8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1831, '9704c950-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1832, '9704c9c8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1833, '9704ca43-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1834, '9704cabe-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1835, '9704cb37-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1836, '9704cbb0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1837, '9704cc2c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1838, '9704cca9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1839, '9704cd21-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1840, '9704cd96-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1841, '9704ce0b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1842, '9704ce87-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1843, '9704ceff-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1844, '9704cf77-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1845, '9704cff7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1846, '9704d080-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1847, '9704d0fe-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1848, '9704d177-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1849, '9704d1ee-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1850, '9704d264-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1851, '9704d2e2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1852, '9704d375-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1853, '9704d3f3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1854, '9704d46f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1855, '9704d4ed-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1856, '9704d56f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1857, '9704d5e8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1858, '9704d661-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1859, '9704d6d9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1860, '9704d751-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1861, '9704d7ce-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1862, '9704d851-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1863, '9704d8d0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1864, '9704d947-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1865, '9704d9bc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1866, '9704da35-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1867, '9704daad-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1868, '9704db23-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1869, '9704db9f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1870, '9704dc19-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1871, '9704dc9c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1872, '9704dd19-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1873, '9704dd93-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1874, '9704de0c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1875, '9704de87-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1876, '9704df07-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1877, '9704df7f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1878, '9704e05c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1879, '9704e0dd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1880, '9704e156-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1881, '9704e1fd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1882, '9704e27a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 20, NULL),
(1883, '989909ed-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1884, '98990c8d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1885, '98990d14-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1886, '98990d79-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1887, '98990dd0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1888, '98990e24-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1889, '98990e76-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1890, '98990ec6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1891, '98990f1c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1892, '98990f6f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1893, '98990fc0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1894, '98991011-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1895, '98991076-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1896, '9899110e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1897, '9899117d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1898, '989911d3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1899, '98991226-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1900, '98991277-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1901, '989912c8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1902, '98991319-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1903, '98991368-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1904, '989913b8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1905, '9899140b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1906, '98991459-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1907, '989914a6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1908, '989914f4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1909, '98991542-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1910, '98991590-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1911, '989915e1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1912, '9899167b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1913, '989916d5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1914, '9899172a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1915, '9899177b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1916, '989917c9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1917, '9899181a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1918, '98991868-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1919, '989918b6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1920, '98991905-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1921, '98991955-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1922, '989919a3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1923, '989919f1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1924, '98991a40-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1925, '98991a90-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1926, '98991ade-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1927, '98991b39-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1928, '98991b8d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1929, '98991bdc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1930, '98991c2b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1931, '98991c78-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1932, '98991cc5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL);
INSERT INTO `Boletos` (`id`, `codigoQR`, `estado`, `precio`, `fechaEmision`, `asiento`, `evento_id`, `orden_id`) VALUES
(1933, '98991d14-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1934, '98991d62-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1935, '98991daf-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1936, '98991ea7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1937, '98991f06-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1938, '98991f60-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1939, '98991fb1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1940, '98992004-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1941, '98992053-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1942, '989920a4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1943, '989920f4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1944, '98992169-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1945, '989921f3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1946, '98992264-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1947, '989922b6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1948, '98992304-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1949, '98992354-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1950, '989923a6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1951, '989923f6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1952, '98992446-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1953, '98992495-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1954, '989924e8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1955, '9899253c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1956, '9899258d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1957, '989925df-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1958, '9899262e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1959, '9899267f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1960, '989926cc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1961, '9899271b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1962, '98992769-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1963, '989927b8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1964, '98992806-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1965, '98992853-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1966, '989928a2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1967, '989928ef-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1968, '9899293e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1969, '9899298c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1970, '989929da-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1971, '98992a29-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1972, '98992a77-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1973, '98992ac6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1974, '98992b14-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1975, '98992b63-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1976, '98992bb1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1977, '98992c00-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1978, '98992c4e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1979, '98992c9d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1980, '98992cea-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1981, '98992d38-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1982, '98992d87-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1983, '98992dd6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1984, '98992e25-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1985, '98992e76-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1986, '98992ec5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1987, '98992f16-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1988, '98992f64-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1989, '98992fb2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1990, '98993003-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1991, '98993052-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1992, '989930a1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1993, '989930ef-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1994, '9899313e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1995, '9899318c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1996, '989931db-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1997, '98993229-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1998, '98993279-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(1999, '989932c7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2000, '98993315-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2001, '98993362-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2002, '989933b0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2003, '989933fe-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2004, '9899344c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2005, '9899349a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2006, '989934e8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2007, '98993537-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2008, '98993585-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2009, '989935d4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2010, '98993622-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2011, '9899367d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2012, '98993710-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2013, '989937a3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2014, '9899383e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2015, '989938c2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2016, '98993948-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2017, '989939e2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2018, '98993a7e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2019, '98993b16-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2020, '98993b70-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2021, '98993bc2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2022, '98993c27-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2023, '98993cba-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2024, '98993d8c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2025, '98993e2a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2026, '98993ecb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2027, '98993f5d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2028, '98993fea-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2029, '98994040-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2030, '989940a7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2031, '98994137-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2032, '989941d0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2033, '9899425e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2034, '989942f5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2035, '98994388-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2036, '98994421-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2037, '989944ae-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2038, '98994543-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2039, '989945e1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2040, '98994668-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2041, '989946fc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2042, '98994791-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2043, '9899481b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2044, '98994872-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2045, '98994901-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2046, '9899499a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2047, '98994a27-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2048, '98994abc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2049, '98994b5b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2050, '98994be3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2051, '98994c3e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2052, '98994cc9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2053, '98994d62-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2054, '98994df0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2055, '98994e87-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2056, '98994f1b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2057, '98994faa-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2058, '98995009-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2059, '98995095-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2060, '989951b5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2061, '98995257-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2062, '989952ef-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2063, '98995386-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2064, '989953e1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2065, '98995470-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2066, '98995507-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2067, '9899559d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2068, '98995630-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2069, '989956c1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2070, '98995756-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2071, '989957ac-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2072, '989957fc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2073, '98995850-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2074, '989958a6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2075, '989958fe-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2076, '98995951-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2077, '989959a3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2078, '989959f4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2079, '98995a44-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2080, '98995a93-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2081, '98995ae2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2082, '98995b36-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2083, '98995b87-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2084, '98995bd9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2085, '98995c2b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2086, '98995c7d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2087, '98995cd6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2088, '98995d28-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2089, '98995d77-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2090, '98995dc8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2091, '98995e18-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2092, '98995e66-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2093, '98995eb6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2094, '98995f06-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2095, '98995f55-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2096, '98995fa3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2097, '98995ff5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2098, '98996044-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2099, '98996099-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2100, '989960e9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2101, '98996138-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2102, '98996189-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2103, '989961d7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2104, '9899622a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2105, '98996279-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2106, '989962c8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2107, '98996318-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2108, '9899636c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2109, '989963bc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2110, '98996413-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2111, '98996556-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2112, '989965f8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2113, '98996653-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2114, '989966a6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2115, '989966f8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2116, '98996748-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2117, '9899679c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2118, '989967ec-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2119, '9899683c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2120, '989968d5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2121, '98996967-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2122, '98996a0b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2123, '98996a89-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2124, '98996b1a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2125, '98996ba6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2126, '98996c36-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2127, '98996cb9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2128, '98996d0c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2129, '98996d8b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2130, '98996e29-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2131, '98996ec6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2132, '98996f4f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2133, '98996fe0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2134, '9899707b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2135, '989970e6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2136, '98997159-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2137, '989971e5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2138, '98997288-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2139, '98997312-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2140, '989973a5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2141, '9899743e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2142, '989974b4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2143, '98997525-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2144, '989975b4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2145, '9899764f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2146, '989976d3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2147, '98997767-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2148, '989977fb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2149, '98997877-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2150, '989978df-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2151, '98997979-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2152, '98997a14-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2153, '98997a9e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2154, '98997b35-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2155, '98997bc9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2156, '98997c42-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2157, '98997ca6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2158, '98997d3a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2159, '98997dd4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2160, '98997e59-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2161, '98997eed-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2162, '98997f89-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2163, '98998001-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2164, '98998075-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2165, '98998104-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2166, '989981a0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2167, '98998229-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2168, '989982bc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2169, '98998350-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2170, '989983b4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2171, '98998438-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2172, '989984cc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2173, '98998561-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2174, '989985ed-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2175, '98998682-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2176, '98998713-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2177, '9899876c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2178, '989987ff-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2179, '98998897-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2180, '98998925-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2181, '989989b5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2182, '98998a4a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2183, '98998ad7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2184, '98998b3e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2185, '98998bfa-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2186, '98998c94-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2187, '98998d28-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2188, '98998db2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2189, '98998e42-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2190, '98998ed2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2191, '98998f3a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2192, '98998f9f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2193, '9899902c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2194, '989990cd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2195, '98999151-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2196, '989991ea-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2197, '9899927e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2198, '989992f9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2199, '9899936d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2200, '98999400-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2201, '98999498-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2202, '98999524-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2203, '989995b6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2204, '9899964a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2205, '989996c9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2206, '9899972f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2207, '989997bb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2208, '98999850-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2209, '989998d4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2210, '9899996b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2211, '989999fd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2212, '98999a7f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2213, '98999add-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2214, '98999b69-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2215, '98999c00-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2216, '98999c8b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2217, '98999d21-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2218, '98999db0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2219, '98999e3c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2220, '98999e99-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2221, '98999f2b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2222, '98999fc3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2223, '9899a051-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2224, '9899a0e9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2225, '9899a178-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2226, '9899a201-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2227, '9899a255-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2228, '9899a2ac-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2229, '9899a300-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2230, '9899a355-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2231, '9899a3c0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2232, '9899a455-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2233, '9899a4f0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2234, '9899a57d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2235, '9899a611-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2236, '9899a6ba-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2237, '9899a723-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2238, '9899a773-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2239, '9899a7c3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2240, '9899a812-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2241, '9899a860-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2242, '9899a914-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2243, '9899a967-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2244, '9899a9b8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2245, '9899aa07-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2246, '9899aa56-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2247, '9899aaa4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2248, '9899aaf2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2249, '9899ab41-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2250, '9899ab92-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2251, '9899abe2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2252, '9899ac2f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2253, '9899ac7f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2254, '9899accd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2255, '9899ad1c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2256, '9899ad6b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2257, '9899adbb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2258, '9899ae0b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2259, '9899ae5e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2260, '9899aead-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2261, '9899aeff-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2262, '9899af4f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2263, '9899af9e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2264, '9899afec-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2265, '9899b03a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2266, '9899b08b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2267, '9899b0d9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2268, '9899b128-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2269, '9899b176-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2270, '9899b1c4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2271, '9899b212-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2272, '9899b260-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2273, '9899b308-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2274, '9899b382-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2275, '9899b3e4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2276, '9899b432-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2277, '9899b484-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2278, '9899b51e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2279, '9899b571-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2280, '9899b5c0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2281, '9899b60f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2282, '9899b65f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2283, '9899b6b5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2284, '9899b703-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2285, '9899b755-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2286, '9899b7a6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2287, '9899b7fa-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2288, '9899b849-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2289, '9899b897-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2290, '9899b8e7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2291, '9899b93a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2292, '9899b98c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2293, '9899b9dd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2294, '9899ba2b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2295, '9899ba79-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2296, '9899bac8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2297, '9899bb17-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2298, '9899bb69-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2299, '9899bbb7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2300, '9899bc05-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2301, '9899bc64-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2302, '9899bcb9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2303, '9899bd0b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2304, '9899bd5b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2305, '9899bdb1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2306, '9899be02-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2307, '9899be53-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2308, '9899bea4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2309, '9899bef3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2310, '9899bf43-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2311, '9899bf99-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2312, '9899bfe8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2313, '9899c039-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2314, '9899c08c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2315, '9899c0db-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2316, '9899c12a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2317, '9899c17c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2318, '9899c1ca-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2319, '9899c218-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2320, '9899c266-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2321, '9899c2b8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2322, '9899c30c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2323, '9899c35a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2324, '9899c3ad-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2325, '9899c41e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2326, '9899c49a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2327, '9899c4ec-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2328, '9899c53a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2329, '9899c58a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2330, '9899c5d9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2331, '9899c627-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2332, '9899c675-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2333, '9899c6c4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2334, '9899c738-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2335, '9899c7c0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2336, '9899c83b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2337, '9899c8c4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2338, '9899c949-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2339, '9899c9d7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2340, '9899ca4d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2341, '9899cac5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2342, '9899cb47-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2343, '9899cbc1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2344, '9899cc42-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2345, '9899ccc6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2346, '9899cd3f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2347, '9899cdb9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2348, '9899ce3a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2349, '9899ceb0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2350, '9899cf2d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2351, '9899cfb2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2352, '9899d02e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2353, '9899d0ae-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2354, '9899d11c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2355, '9899d16d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2356, '9899d1be-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2357, '9899d20e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2358, '9899d27e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2359, '9899d2f0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2360, '9899d35f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2361, '9899d3d2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2362, '9899d445-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2363, '9899d4c0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2364, '9899d53a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2365, '9899d5af-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2366, '9899d623-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2367, '9899d697-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2368, '9899d70b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2369, '9899d782-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2370, '9899d7fd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2371, '9899d859-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2372, '9899d8ad-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2373, '9899d8ff-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2374, '9899d94e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2375, '9899d9d8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2376, '9899da2c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2377, '9899da7c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2378, '9899dacb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2379, '9899db1a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2380, '9899db68-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2381, '9899dbb7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2382, '9899dc04-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 50.00, '2026-04-20', NULL, 24, NULL),
(2383, '998db85b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2384, '998dbaba-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2385, '998dbb58-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2386, '998dbbbd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2387, '998dbc14-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2388, '998dbc6d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2389, '998dbcc3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2390, '998dbd16-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2391, '998dbd6d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2392, '998dbdc0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2393, '998dbe11-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2394, '998dbe6c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2395, '998dbebe-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2396, '998dbf11-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2397, '998dbf62-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2398, '998dbfbb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2399, '998dc00b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2400, '998dc05b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2401, '998dc0a9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2402, '998dc0f8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2403, '998dc148-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2404, '998dc194-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2405, '998dc1e3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2406, '998dc232-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2407, '998dc281-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2408, '998dc2d1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2409, '998dc320-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2410, '998dc36e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2411, '998dc3ba-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2412, '998dc407-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2413, '998dc455-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2414, '998dc4a6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2415, '998dc4f6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2416, '998dc544-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2417, '998dc590-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2418, '998dc5df-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2419, '998dc62c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2420, '998dc67b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2421, '998dc6ca-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2422, '998dc719-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2423, '998dc766-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2424, '998dc87f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2425, '998dc8db-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2426, '998dc92e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2427, '998dc981-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2428, '998dc9d1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2429, '998dca21-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2430, '998dca74-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2431, '998dcac8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2432, '998dcb19-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2433, '998dcb69-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2434, '998dcbbb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2435, '998dcc12-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2436, '998dcc60-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2437, '998dccb1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2438, '998dccff-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2439, '998dcd4f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2440, '998dcd9e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2441, '998dcdf2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2442, '998dce41-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2443, '998dce92-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2444, '998dcee1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2445, '998dcf31-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2446, '998dcf81-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL);
INSERT INTO `Boletos` (`id`, `codigoQR`, `estado`, `precio`, `fechaEmision`, `asiento`, `evento_id`, `orden_id`) VALUES
(2447, '998dcfd0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2448, '998dd01e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2449, '998dd06d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2450, '998dd0bc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2451, '998dd10c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2452, '998dd15a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2453, '998dd1a9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2454, '998dd1f8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2455, '998dd249-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2456, '998dd298-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2457, '998dd2ea-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2458, '998dd33b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2459, '998dd38d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2460, '998dd3dc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2461, '998dd42b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2462, '998dd479-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2463, '998dd4c8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2464, '998dd517-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2465, '998dd566-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2466, '998dd5b6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2467, '998dd604-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2468, '998dd657-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2469, '998dd6de-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2470, '998dd72e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2471, '998dd77e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2472, '998dd7cc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2473, '998dd81c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2474, '998dd86c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2475, '998dd8bb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2476, '998dd90b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2477, '998dd95a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2478, '998dd9a9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2479, '998dd9f8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2480, '998dda48-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2481, '998dda97-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2482, '998ddaeb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2483, '998ddb39-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2484, '998ddb88-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2485, '998ddbd6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2486, '998ddc26-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2487, '998ddc75-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2488, '998ddcc3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2489, '998ddd13-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2490, '998ddd66-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2491, '998dddb3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2492, '998dde02-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2493, '998dde50-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2494, '998ddea0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2495, '998ddeee-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2496, '998ddf42-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2497, '998ddf90-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2498, '998ddfdf-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2499, '998de030-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2500, '998de083-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2501, '998de0d3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2502, '998de122-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2503, '998de173-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2504, '998de1c2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2505, '998de210-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2506, '998de260-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2507, '998de2ae-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2508, '998de2fc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2509, '998de34a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2510, '998de399-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2511, '998de3e9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2512, '998de438-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2513, '998de487-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2514, '998de4d6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2515, '998de525-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2516, '998de575-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2517, '998de5c5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2518, '998de616-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2519, '998de666-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2520, '998de6b9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2521, '998de708-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2522, '998de759-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2523, '998de7a8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2524, '998de7f7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2525, '998de845-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2526, '998de895-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2527, '998de8e5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2528, '998de933-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2529, '998de982-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2530, '998de9d2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2531, '998dea21-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2532, '998dea71-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-20', NULL, 26, NULL),
(2533, '9abc5242-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2534, '9abc5488-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2535, '9abc5511-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2536, '9abc5576-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2537, '9abc55d2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2538, '9abc5628-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2539, '9abc567a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2540, '9abc56d0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2541, '9abc5726-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2542, '9abc5778-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2543, '9abc5bf3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2544, '9abc5c5c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2545, '9abc5cb5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2546, '9abc5d0f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2547, '9abc5d61-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2548, '9abc5db5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2549, '9abc5e0b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2550, '9abc5e5e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2551, '9abc5eb1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2552, '9abc5eff-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2553, '9abc5f50-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2554, '9abc5fa0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2555, '9abc5ff4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2556, '9abc6045-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2557, '9abc6099-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2558, '9abc60ed-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2559, '9abc613d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2560, '9abc6191-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2561, '9abc61e4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2562, '9abc6238-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2563, '9abc6289-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2564, '9abc62d9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2565, '9abc632d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2566, '9abc637f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2567, '9abc63d0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2568, '9abc6420-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2569, '9abc646f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2570, '9abc64c2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2571, '9abc6512-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2572, '9abc6560-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2573, '9abc65b6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2574, '9abc6606-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2575, '9abc6656-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2576, '9abc66a6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2577, '9abc66f6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2578, '9abc6747-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2579, '9abc6795-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2580, '9abc67e8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2581, '9abc6837-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2582, '9abc688b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2583, '9abc68db-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2584, '9abc692b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2585, '9abc6979-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2586, '9abc69cd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2587, '9abc6a1e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2588, '9abc6a6d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2589, '9abc6abf-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2590, '9abc6b10-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2591, '9abc6ba2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2592, '9abc6bf7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2593, '9abc6c4f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2594, '9abc6c9f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2595, '9abc6cee-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2596, '9abc6d3d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2597, '9abc6d8d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2598, '9abc6ddc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2599, '9abc6e2b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2600, '9abc6e79-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2601, '9abc6eca-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2602, '9abc6f1b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2603, '9abc6f6c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2604, '9abc6fbb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2605, '9abc7009-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2606, '9abc70b4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2607, '9abc7109-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2608, '9abc715c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2609, '9abc71ad-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2610, '9abc71ff-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2611, '9abc724e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2612, '9abc729e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2613, '9abc72ed-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2614, '9abc733d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2615, '9abc7397-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2616, '9abc73e9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2617, '9abc743a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2618, '9abc748a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2619, '9abc74dc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2620, '9abc7579-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2621, '9abc75ce-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2622, '9abc7621-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2623, '9abc7673-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2624, '9abc76c4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2625, '9abc7716-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2626, '9abc7768-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2627, '9abc77b7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2628, '9abc7807-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2629, '9abc7857-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2630, '9abc78a8-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2631, '9abc78f7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2632, '9abc7946-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 70.00, '2026-04-20', NULL, 30, NULL),
(2633, '9bcca486-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2634, '9bcca72f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2635, '9bcca7de-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2636, '9bcca872-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2637, '9bcca8fa-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2638, '9bcca97b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2639, '9bcca9f9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2640, '9bccaa7e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2641, '9bccaafc-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2642, '9bccab77-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2643, '9bccabf5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2644, '9bccac74-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2645, '9bccacef-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2646, '9bccad74-3ced-11f1-8a19-ee52d01e255d', 'Vendido', 99.00, '2026-04-20', 'Asiento 14', 32, 28),
(2647, '9bccadf4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2648, '9bccae75-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2649, '9bccaeef-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2650, '9bccaf6d-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2651, '9bccaff2-3ced-11f1-8a19-ee52d01e255d', 'Vendido', 99.00, '2026-04-20', 'Asiento 19', 32, 27),
(2653, '9f8706b4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2654, '9f870967-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2655, '9f870a63-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2656, '9f870b13-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2657, '9f870b8e-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2658, '9f870c21-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2659, '9f870cb9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2660, '9f870d4c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2661, '9f870db0-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2662, '9f870e48-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2663, '9f870edb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2664, '9f870f5a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2665, '9f870fc3-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2666, '9f871062-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2667, '9f8710f6-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2668, '9f871166-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2669, '9f8711e1-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2670, '9f87127a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2671, '9f87133b-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2672, '9f8713c7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2673, '9f871463-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2674, '9f871502-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2675, '9f8715a4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2676, '9f871635-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2677, '9f8716bd-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2678, '9f871714-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2679, '9f871765-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2680, '9f8717f5-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2681, '9f871891-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2682, '9f87192a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2683, '9f8719c4-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2684, '9f871a58-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2685, '9f871ae2-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2686, '9f871b6a-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2687, '9f871bbf-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2688, '9f871c30-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2689, '9f871caf-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2690, '9f871d34-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2691, '9f871da9-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2692, '9f871e1f-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2693, '9f871e93-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2694, '9f871f0c-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2695, '9f871f83-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2696, '9f871ffb-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2697, '9f872074-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2698, '9f872109-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2699, '9f8721ae-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2700, '9f872243-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2701, '9f8722c7-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2702, '9f872319-3ced-11f1-8a19-ee52d01e255d', 'Disponible', 80.00, '2026-04-20', NULL, 34, NULL),
(2703, '139e8baf-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2704, '139e8e82-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2705, '139e8f61-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2706, '139e9003-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2707, '139e9093-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2708, '139e912c-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2709, '139e91b8-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2710, '139e923c-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2711, '139e92c9-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2712, '139e935a-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2713, '139e93ec-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2714, '139e9472-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2715, '139e94f4-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2716, '139e9581-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2717, '139e960e-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2718, '139e9694-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2719, '139e971b-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2720, '139e97a3-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2721, '139e982a-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2722, '139e98ac-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2723, '139e9935-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2724, '139e99ba-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2725, '139e9a3c-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2726, '139e9abe-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2727, '139e9b42-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2728, '139e9bc5-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2729, '139e9c4b-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2730, '139e9ccd-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2731, '139e9d4c-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2732, '139e9dcb-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2733, '139e9e52-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2734, '139e9ed4-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2735, '139e9f54-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2736, '139e9fd6-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2737, '139ea059-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2738, '139ea0da-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2739, '139ea15d-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2740, '139ea1dc-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2741, '139ea25b-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2742, '139ea2dd-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2743, '139ea35c-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2744, '139ea3dd-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2745, '139ea465-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2746, '139ea4f4-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2747, '139ea57d-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2748, '139ea608-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2749, '139ea697-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2750, '139ea722-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2751, '139ea7aa-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2752, '139ea835-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2753, '139ea8fd-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2754, '139ea996-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2755, '139eaa21-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2756, '139eaaad-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2757, '139eab3b-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2758, '139eabc9-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2759, '139eac51-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2760, '139eacdb-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2761, '139ead65-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2762, '139eadf2-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2763, '139eae7d-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2764, '139eaf10-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2765, '139eaf9b-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2766, '139eb028-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2767, '139eb0b8-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2768, '139eb142-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2769, '139eb1c2-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2770, '139eb23f-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2771, '139eb2c9-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2772, '139eb352-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2773, '139eb3d2-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2774, '139eb457-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2775, '139eb4e2-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2776, '139eb570-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2777, '139eb5f8-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2778, '139eb67b-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2779, '139eb6fc-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2780, '139eb780-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2781, '139eb801-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2782, '139eb883-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2783, '139eb907-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2784, '139eb98b-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2785, '139eba0e-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2786, '139eba91-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2787, '139ebb12-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2788, '139ebca1-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2789, '139ebd78-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2790, '139ebe04-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2791, '139ebe87-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2792, '139ebf12-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2793, '139ebf9a-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2794, '139ec860-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2795, '139ec988-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2796, '139eca28-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2797, '139ecac2-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2798, '139ecb56-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2799, '139ecbd9-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2800, '139ecc66-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2801, '139eccfb-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2802, '139ecd85-3cef-11f1-8a19-ee52d01e255d', 'Disponible', 34.00, '2026-04-20', NULL, 36, NULL),
(2803, '1fa01f51-3d07-11f1-8a19-ee52d01e255d', 'Disponible', 99.00, '2026-04-20', NULL, 32, NULL),
(2804, '531b0a04-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2805, '531b0e11-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2806, '531b0efa-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2807, '531b0f80-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2808, '531b0fe2-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2809, '531b103c-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2810, '531b10a2-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2811, '531b1133-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2812, '531b11b2-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2813, '531b1208-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2814, '531b125c-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2815, '531b12ed-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2816, '531b1368-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2817, '531b13c0-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2818, '531b1414-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2819, '531b149b-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2820, '531b152e-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2821, '531b15bb-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2822, '531b1645-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2823, '531b16d5-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2824, '531b1754-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2825, '531b17d8-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2826, '531b186d-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2827, '531b18fa-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2828, '531b1983-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2829, '531b1a0a-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2830, '531b1a74-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2831, '531b1afb-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2832, '531b1b76-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2833, '531b1bf1-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2834, '531b1c62-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2835, '531b1cf6-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2836, '531b1d86-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2837, '531b1e11-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2838, '531b1e7e-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2839, '531b1ed4-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2840, '531b1f29-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2841, '531b1f7d-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2842, '531b1fd2-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2843, '531b2083-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2844, '531b210f-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2845, '531b219f-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2846, '531b2222-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2847, '531b22ad-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2848, '531b233b-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2849, '531b23c8-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2850, '531b244a-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2851, '531b24c6-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2852, '531b2548-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2853, '531b25c7-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2854, '531b2639-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2855, '531b26b5-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2856, '531b2730-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2857, '531b27b1-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2858, '531b2838-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2859, '531b28c1-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2860, '531b294e-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2861, '531b29d1-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2862, '531b2a54-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2863, '531b2acf-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2864, '531b2b47-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2865, '531b3b78-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2866, '531b3c48-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2867, '531b3ce0-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2868, '531b3d66-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2869, '531b3df2-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2870, '531b3e67-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2871, '531b3ebc-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2872, '531b3f0f-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2873, '531b3f62-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2874, '531b3fb5-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2875, '531b4030-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2876, '531b40bf-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2877, '531b4142-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2878, '531b4199-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2879, '531b41ed-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2880, '531b4240-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2881, '531b4292-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2882, '531b42e3-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2883, '531b4334-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2884, '531b43b6-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2885, '531b4444-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2886, '531b449e-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2887, '531b44f3-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2888, '531b455d-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2889, '531b45ea-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2890, '531b465e-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2891, '531b46b4-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2892, '531b4706-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2893, '531b47f8-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2894, '531b4864-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2895, '531b48ba-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2896, '531b490c-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2897, '531b4969-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2898, '531b49f5-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2899, '531b4a6c-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2900, '531b4abe-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2901, '531b4b1b-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2902, '531b4b6d-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL),
(2903, '531b4bbf-3d1c-11f1-8a19-ee52d01e255d', 'Disponible', 60.00, '2026-04-21', NULL, 38, NULL);

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `Carritos`
--

CREATE TABLE `Carritos` (
  `id` int(11) NOT NULL,
  `usuario_id` int(11) DEFAULT NULL,
  `items` longtext CHARACTER SET utf8mb4 COLLATE utf8mb4_bin DEFAULT NULL CHECK (json_valid(`items`)),
  `fechaCreacion` date DEFAULT curdate()
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Volcado de datos para la tabla `Carritos`
--

INSERT INTO `Carritos` (`id`, `usuario_id`, `items`, `fechaCreacion`) VALUES
(1, 1, '[]', '2026-04-04'),
(2, 2, '[]', '2026-04-04'),
(3, 3, '[]', '2026-04-04'),
(11, 11, '[]', '2026-04-18'),
(12, 12, '[]', '2026-04-18'),
(13, 13, '[]', '2026-04-20'),
(14, 14, '[]', '2026-04-20'),
(15, 15, '[]', '2026-04-20'),
(16, 16, '[]', '2026-04-20');

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `Eventos`
--

CREATE TABLE `Eventos` (
  `id` int(11) NOT NULL,
  `titulo` varchar(200) NOT NULL,
  `fecha` datetime NOT NULL,
  `ubicacion` varchar(255) DEFAULT NULL,
  `capacidad` int(11) DEFAULT NULL,
  `descripcion` text DEFAULT NULL,
  `categoria` varchar(100) DEFAULT NULL,
  `estado` varchar(50) DEFAULT NULL,
  `organizador_id` int(11) DEFAULT NULL,
  `url` varchar(500) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Volcado de datos para la tabla `Eventos`
--

INSERT INTO `Eventos` (`id`, `titulo`, `fecha`, `ubicacion`, `capacidad`, `descripcion`, `categoria`, `estado`, `organizador_id`, `url`) VALUES
(18, 'Feria de Hagodo', '2026-05-25 19:30:00', 'sonora', 61, 'hay juegos mecanicos y sobre todo comida de todo tipo de feria para disfrutrar con la familia', 'fiesta', 'Activo', 2, 'https://i0.wp.com/sanluisrc.gob.mx/wp-content/uploads/2025/10/67568498-2a0e-4a69-a9ee-ad7e14a9cc9f.jpg?fit=1280%2C720&ssl=1'),
(19, 'gta san andreas', '2026-04-20 12:00:00', 'sonora', 200, 'ven ala plaza a recibir un plomo de gran amigo SJ', 'Festival', 'Activo', 2, 'https://static.wikia.nocookie.net/esgta/images/5/5d/Funland.png/revision/latest?cb=20121228030039'),
(20, 'feria', '2026-04-20 12:00:00', 'san luis', 200, 'xdxd', 'Deportes', 'Activo', 2, 'https://www.hotelesboutique.com/wp-content/uploads/bfi_thumb/xhoteles-boutique-de-mexico-enterate-las-4-ferias-mas-populares-y-concurridas-en-mexico-31d8h0jri4m5jx23my6yv4.jpg.pagespeed.ic.o--lwhANfh.jpg'),
(24, 'Nuevo evento', '2026-04-25 12:00:00', 'san luis', 500, 'lallaallalal', 'Conferencia', 'Activo', 2, 'https://www.elimparcial.com/resizer/v2/AWGS6QSW3NBCPHK3HF3MIPTDWY.jpg?auth=7b642b4c4b8eb035e58859731f437ccaa478c6c284ad80ca4d9e5c4f24f7aafb&smart=true&width=1200&height=800&quality=70'),
(26, 'NEW ORLEANDSs', '2026-05-25 12:00:00', 'MEXICOh', 150, 'lugark', 'Galas', 'Activo', 2, 'https://oem.com.mx/tribunadesanluis/img/24645642/1751953150/BASE_LANDSCAPE/1200/image.webp'),
(30, 'Final de Champions League', '2026-08-22 12:00:00', 'S.L.R.C', 100, 'disfruta de Nuestro Evento de futbolt juega y gana el primer premio y obtienen 10,000', 'Deportes', 'Activo', 2, 'https://lh4.googleusercontent.com/proxy/aMWVAOqP825kiupOIz63DGFrKvLAei3fDz8ph1mLxLMVr_9c0PyeoOm7Acr8unWMF3QpBSc7N9gA2LNfL2pmWLTHHgho1G_oKAEVYlD2vlYVlo4A3MPy'),
(32, 'You meet Christian Nodal', '2026-08-03 20:00:00', 'Houston, U.S.A', 20, 'Quieres conocer a Christian', 'General', 'Activo', 2, 'https://encrypted-tbn0.gstatic.com/images?q=tbn:ANd9GcRJKlcBpqmHx71-90BBPJsXxkyES869v1l9T_-4y2R5JnDMmuVoKqzXw17Ox-SOY2L4kB9iAqi7SeHRG9m4QF-O1krsThXa1s0tsNGXGjQ&s'),
(34, 'Spider man', '2026-05-25 16:17:00', 'sonora', 50, 'observa al gran spiderman con sus increible habilidades arácnidas', 'Teatro', 'Activo', 2, 'https://static.wikia.nocookie.net/spiderman/images/5/55/Poderes_aracnidos_.png/revision/latest?cb=20131125211725&path-prefix=es'),
(36, 'Salon de Baile', '2026-05-30 08:13:00', 'sonora', 100, 've al evento y disfruta de grandiosos momentos en el salon', 'salon', 'Activo', 2, 'https://www.agenciabloody.com/wp-content/uploads/2023/11/que-es-un-evento-corporativo.jpg'),
(38, 'DEAD', '2026-04-25 12:00:00', 'sonora', 100, 'VEN  y disfruta un tiempo de terror', 'Teatro', 'Activo', 2, 'https://img.chilango.com/2022/10/eventos-zombie-1024x576.png');

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `Notificaciones`
--

CREATE TABLE `Notificaciones` (
  `id` int(11) NOT NULL,
  `usuario_id` int(11) DEFAULT NULL,
  `tipo` varchar(50) DEFAULT NULL,
  `mensaje` text DEFAULT NULL,
  `fechaEnvio` datetime DEFAULT NULL,
  `estado` varchar(50) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `Ordenes`
--

CREATE TABLE `Ordenes` (
  `id` int(11) NOT NULL,
  `total` decimal(10,2) NOT NULL,
  `fecha` timestamp NULL DEFAULT current_timestamp(),
  `usuario_id` int(11) DEFAULT NULL,
  `estado` varchar(50) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Volcado de datos para la tabla `Ordenes`
--

INSERT INTO `Ordenes` (`id`, `total`, `fecha`, `usuario_id`, `estado`) VALUES
(22, 100.00, '2026-04-20 19:18:57', 3, 'Confirmada'),
(23, 200.00, '2026-04-20 21:14:17', 3, 'Confirmada'),
(24, 80.00, '2026-04-20 21:17:27', 3, 'Confirmada'),
(25, 80.00, '2026-04-20 21:18:19', 3, 'Confirmada'),
(27, 99.00, '2026-04-20 22:55:01', 12, 'Confirmada'),
(28, 99.00, '2026-04-20 23:02:56', 16, 'Confirmada'),
(29, 100.00, '2026-04-21 00:50:23', 12, 'Confirmada'),
(30, 100.00, '2026-04-21 02:46:28', 12, 'Confirmada');

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `Organizadores`
--

CREATE TABLE `Organizadores` (
  `usuario_id` int(11) NOT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Volcado de datos para la tabla `Organizadores`
--

INSERT INTO `Organizadores` (`usuario_id`) VALUES
(2),
(13),
(14),
(15);

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `Pagos`
--

CREATE TABLE `Pagos` (
  `id` int(11) NOT NULL,
  `orden_id` int(11) DEFAULT NULL,
  `metodo` varchar(50) DEFAULT NULL,
  `estado` varchar(50) DEFAULT NULL,
  `monto` decimal(10,2) DEFAULT NULL,
  `referenciaTransaccion` varchar(255) DEFAULT NULL,
  `fechaPago` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Volcado de datos para la tabla `Pagos`
--

INSERT INTO `Pagos` (`id`, `orden_id`, `metodo`, `estado`, `monto`, `referenciaTransaccion`, `fechaPago`) VALUES
(22, 22, 'Stripe', 'Completado', 100.00, 'c782ab98-3ced-11f1-8a19-ee52d01e255d', '2026-04-20 19:18:57'),
(23, 23, 'Stripe', 'Completado', 200.00, 'e44c61a7-3cfd-11f1-8a19-ee52d01e255d', '2026-04-20 21:14:17'),
(24, 24, 'Stripe', 'Completado', 80.00, '5544420d-3cfe-11f1-8a19-ee52d01e255d', '2026-04-20 21:17:27'),
(25, 25, 'Stripe', 'Completado', 80.00, '7435dfcb-3cfe-11f1-8a19-ee52d01e255d', '2026-04-20 21:18:19'),
(27, 27, 'Stripe', 'Completado', 99.00, 'f6b17d0c-3d0b-11f1-8a19-ee52d01e255d', '2026-04-20 22:55:01'),
(28, 28, 'Stripe', 'Completado', 99.00, '11a9b045-3d0d-11f1-8a19-ee52d01e255d', '2026-04-20 23:02:56'),
(29, 29, 'Stripe', 'Completado', 100.00, '14c02c98-3d1c-11f1-8a19-ee52d01e255d', '2026-04-21 00:50:24'),
(30, 30, 'Stripe', 'Completado', 100.00, '4bbca1a9-3d2c-11f1-8a19-ee52d01e255d', '2026-04-21 02:46:28');

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `Reportes`
--

CREATE TABLE `Reportes` (
  `id` int(11) NOT NULL,
  `tipo` varchar(100) DEFAULT NULL,
  `fechaGeneracion` timestamp NULL DEFAULT current_timestamp(),
  `contenido` text DEFAULT NULL,
  `generadoPor_id` int(11) DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Volcado de datos para la tabla `Reportes`
--

INSERT INTO `Reportes` (`id`, `tipo`, `fechaGeneracion`, `contenido`, `generadoPor_id`) VALUES
(1, '1', '2026-04-19 14:39:29', 'Reporte consolidado de: 1', NULL);

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `Usuarios`
--

CREATE TABLE `Usuarios` (
  `id` int(11) NOT NULL,
  `nombre` varchar(100) NOT NULL,
  `email` varchar(150) NOT NULL,
  `password` varchar(255) NOT NULL,
  `tipo` varchar(50) DEFAULT NULL,
  `fechaRegistro` date DEFAULT curdate(),
  `ultimoLogin` date DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

--
-- Volcado de datos para la tabla `Usuarios`
--

INSERT INTO `Usuarios` (`id`, `nombre`, `email`, `password`, `tipo`, `fechaRegistro`, `ultimoLogin`) VALUES
(1, 'ismael', 'ismaelsalazarnegrete20@gmail.com', 'meliodas123', 'Administrador', '2026-04-04', '2026-04-21'),
(2, 'zatdiel', 'zatdielsancheznegrete2@gmail.com', 'sanchez123', 'Organizador', '2026-04-04', '2026-04-21'),
(3, 'Ramon VA', 'RamonVargasAntolin425@gmail.com', 'Vargas123', 'Cliente', '2026-04-04', '2026-04-21'),
(11, 'Ramon Alexandro', 'aralyvargas74@gmail.com', '123456', 'Cliente', '2026-04-18', '2026-04-18'),
(12, 'Juan', 'juan@gmail.com', '123456', 'Cliente', '2026-04-18', '2026-04-21'),
(13, 'MARIA ANTONIETA', 'Maria.gmail.com', 'Maria', 'Organizador', '2026-04-20', NULL),
(14, 'Armando', 'Armandonoreal780@gmail.com', '123456789', 'Organizador', '2026-04-20', '2026-04-21'),
(15, 'Rosa', 'Rosa@', 'Rosa', 'Organizador', '2026-04-20', NULL),
(16, 'Yazmin', 'ara12@gmail.com', 'ara123', 'Cliente', '2026-04-20', '2026-04-20');

--
-- Índices para tablas volcadas
--

--
-- Indices de la tabla `Administradores`
--
ALTER TABLE `Administradores`
  ADD PRIMARY KEY (`usuario_id`);

--
-- Indices de la tabla `Boletos`
--
ALTER TABLE `Boletos`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `codigoQR` (`codigoQR`),
  ADD KEY `fk_boleto_evento` (`evento_id`),
  ADD KEY `fk_boleto_orden` (`orden_id`);

--
-- Indices de la tabla `Carritos`
--
ALTER TABLE `Carritos`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_carrito_usuario` (`usuario_id`);

--
-- Indices de la tabla `Eventos`
--
ALTER TABLE `Eventos`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_evento_organizador` (`organizador_id`);

--
-- Indices de la tabla `Notificaciones`
--
ALTER TABLE `Notificaciones`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_notif_usuario` (`usuario_id`);

--
-- Indices de la tabla `Ordenes`
--
ALTER TABLE `Ordenes`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_orden_usuario` (`usuario_id`);

--
-- Indices de la tabla `Organizadores`
--
ALTER TABLE `Organizadores`
  ADD PRIMARY KEY (`usuario_id`);

--
-- Indices de la tabla `Pagos`
--
ALTER TABLE `Pagos`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_pago_orden` (`orden_id`);

--
-- Indices de la tabla `Reportes`
--
ALTER TABLE `Reportes`
  ADD PRIMARY KEY (`id`),
  ADD KEY `fk_reporte_admin` (`generadoPor_id`);

--
-- Indices de la tabla `Usuarios`
--
ALTER TABLE `Usuarios`
  ADD PRIMARY KEY (`id`),
  ADD UNIQUE KEY `email` (`email`);

--
-- AUTO_INCREMENT de las tablas volcadas
--

--
-- AUTO_INCREMENT de la tabla `Boletos`
--
ALTER TABLE `Boletos`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2904;

--
-- AUTO_INCREMENT de la tabla `Carritos`
--
ALTER TABLE `Carritos`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=17;

--
-- AUTO_INCREMENT de la tabla `Eventos`
--
ALTER TABLE `Eventos`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=39;

--
-- AUTO_INCREMENT de la tabla `Notificaciones`
--
ALTER TABLE `Notificaciones`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT de la tabla `Ordenes`
--
ALTER TABLE `Ordenes`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=31;

--
-- AUTO_INCREMENT de la tabla `Pagos`
--
ALTER TABLE `Pagos`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=31;

--
-- AUTO_INCREMENT de la tabla `Reportes`
--
ALTER TABLE `Reportes`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT de la tabla `Usuarios`
--
ALTER TABLE `Usuarios`
  MODIFY `id` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=17;

--
-- Restricciones para tablas volcadas
--

--
-- Filtros para la tabla `Administradores`
--
ALTER TABLE `Administradores`
  ADD CONSTRAINT `fk_admin_usuario` FOREIGN KEY (`usuario_id`) REFERENCES `Usuarios` (`id`) ON DELETE CASCADE;

--
-- Filtros para la tabla `Boletos`
--
ALTER TABLE `Boletos`
  ADD CONSTRAINT `fk_boleto_evento` FOREIGN KEY (`evento_id`) REFERENCES `Eventos` (`id`) ON DELETE CASCADE,
  ADD CONSTRAINT `fk_boleto_orden` FOREIGN KEY (`orden_id`) REFERENCES `Ordenes` (`id`) ON DELETE CASCADE;

--
-- Filtros para la tabla `Carritos`
--
ALTER TABLE `Carritos`
  ADD CONSTRAINT `fk_carrito_usuario` FOREIGN KEY (`usuario_id`) REFERENCES `Usuarios` (`id`) ON DELETE CASCADE;

--
-- Filtros para la tabla `Eventos`
--
ALTER TABLE `Eventos`
  ADD CONSTRAINT `fk_evento_organizador` FOREIGN KEY (`organizador_id`) REFERENCES `Organizadores` (`usuario_id`) ON DELETE SET NULL;

--
-- Filtros para la tabla `Notificaciones`
--
ALTER TABLE `Notificaciones`
  ADD CONSTRAINT `fk_notif_usuario` FOREIGN KEY (`usuario_id`) REFERENCES `Usuarios` (`id`) ON DELETE CASCADE;

--
-- Filtros para la tabla `Ordenes`
--
ALTER TABLE `Ordenes`
  ADD CONSTRAINT `fk_orden_usuario` FOREIGN KEY (`usuario_id`) REFERENCES `Usuarios` (`id`) ON DELETE CASCADE;

--
-- Filtros para la tabla `Organizadores`
--
ALTER TABLE `Organizadores`
  ADD CONSTRAINT `fk_org_usuario` FOREIGN KEY (`usuario_id`) REFERENCES `Usuarios` (`id`) ON DELETE CASCADE;

--
-- Filtros para la tabla `Pagos`
--
ALTER TABLE `Pagos`
  ADD CONSTRAINT `fk_pago_orden` FOREIGN KEY (`orden_id`) REFERENCES `Ordenes` (`id`) ON DELETE CASCADE;

--
-- Filtros para la tabla `Reportes`
--
ALTER TABLE `Reportes`
  ADD CONSTRAINT `fk_reporte_admin` FOREIGN KEY (`generadoPor_id`) REFERENCES `Administradores` (`usuario_id`) ON DELETE SET NULL;
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;

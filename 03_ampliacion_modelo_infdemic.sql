-- =========================================================
-- INFDEMIC - Ampliación compatible del modelo de datos
-- Mantiene las tablas y columnas usadas por la demo actual.
-- Añade el modelo ampliado sin borrar los datos existentes.
-- Ejecutar como root:
-- sudo mysql infdemic < /opt/infdemic/03_ampliacion_modelo.sql
-- =========================================================

USE infdemic;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 1;

-- =========================================================
-- 1. TABLAS MAESTRAS NUEVAS
-- =========================================================

CREATE TABLE IF NOT EXISTS hospitales (
    id_hospital INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(150) NOT NULL UNIQUE,
    direccion VARCHAR(200) NULL,
    ciudad VARCHAR(100) NULL,
    provincia VARCHAR(100) NULL,
    comunidad_autonoma VARCHAR(100) NULL,
    telefono VARCHAR(30) NULL,
    email VARCHAR(150) NULL,
    creado_en TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS roles (
    id_rol INT AUTO_INCREMENT PRIMARY KEY,
    nombre_rol VARCHAR(50) NOT NULL UNIQUE,
    descripcion VARCHAR(255) NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS familias_bacterianas (
    id_familia INT AUTO_INCREMENT PRIMARY KEY,
    nombre_familia VARCHAR(120) NOT NULL UNIQUE,
    descripcion TEXT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS antibioticos (
    id_antibiotico INT AUTO_INCREMENT PRIMARY KEY,
    nombre VARCHAR(120) NOT NULL UNIQUE,
    grupo_farmacologico VARCHAR(120) NULL,
    descripcion TEXT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 2. PROCEDIMIENTO AUXILIAR PARA AÑADIR COLUMNAS SOLO SI FALTAN
-- =========================================================

DROP PROCEDURE IF EXISTS add_column_if_missing;

DELIMITER $$

CREATE PROCEDURE add_column_if_missing(
    IN p_tabla VARCHAR(64),
    IN p_columna VARCHAR(64),
    IN p_definicion TEXT
)
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM information_schema.COLUMNS
        WHERE TABLE_SCHEMA = DATABASE()
          AND TABLE_NAME = p_tabla
          AND COLUMN_NAME = p_columna
    ) THEN
        SET @sql_columna = CONCAT(
            'ALTER TABLE `',
            p_tabla,
            '` ADD COLUMN `',
            p_columna,
            '` ',
            p_definicion
        );

        PREPARE sentencia_columna FROM @sql_columna;
        EXECUTE sentencia_columna;
        DEALLOCATE PREPARE sentencia_columna;
    END IF;
END$$

DELIMITER ;

-- =========================================================
-- 3. AMPLIAR LAS TABLAS QUE YA USA LA DEMO
-- =========================================================
-- No se eliminan las columnas antiguas porque server.js las utiliza.

CALL add_column_if_missing(
    'usuarios',
    'apellidos',
    'VARCHAR(100) NULL AFTER nombre'
);

CALL add_column_if_missing(
    'usuarios',
    'id_rol',
    'INT NULL AFTER rol'
);

CALL add_column_if_missing(
    'usuarios',
    'id_hospital',
    'INT NULL AFTER id_rol'
);

CALL add_column_if_missing(
    'usuarios',
    'activo',
    'BOOLEAN NOT NULL DEFAULT TRUE AFTER id_hospital'
);

CALL add_column_if_missing(
    'pacientes',
    'fecha_nacimiento',
    'DATE NULL AFTER sexo'
);

CALL add_column_if_missing(
    'pacientes',
    'id_hospital',
    'INT NULL AFTER edad'
);

CALL add_column_if_missing(
    'casos_clinicos',
    'id_paciente',
    'INT NULL AFTER id_caso'
);

CALL add_column_if_missing(
    'casos_clinicos',
    'id_hospital',
    'INT NULL AFTER id_paciente'
);

CALL add_column_if_missing(
    'casos_clinicos',
    'fecha_deteccion',
    'DATE NULL AFTER fecha'
);

CALL add_column_if_missing(
    'casos_clinicos',
    'estado',
    'ENUM(''abierto'', ''en_seguimiento'', ''cerrado'') NOT NULL DEFAULT ''abierto'' AFTER fecha_deteccion'
);

CALL add_column_if_missing(
    'bacterias',
    'id_familia',
    'INT NULL AFTER familia'
);

CALL add_column_if_missing(
    'resistencias',
    'id_bacteria',
    'INT NULL AFTER bacteria'
);

CALL add_column_if_missing(
    'resistencias',
    'id_antibiotico',
    'INT NULL AFTER antibiotico'
);

CALL add_column_if_missing(
    'resistencias',
    'fecha_registro',
    'DATETIME NULL DEFAULT CURRENT_TIMESTAMP AFTER nivel'
);

DROP PROCEDURE IF EXISTS add_column_if_missing;

-- =========================================================
-- 4. DATOS MAESTROS INICIALES
-- =========================================================

INSERT INTO roles (
    nombre_rol,
    descripcion
) VALUES
(
    'medico',
    'Consulta casos clínicos, bacterias y resistencias.'
),
(
    'investigador',
    'Consulta y registra bacterias y resistencias.'
),
(
    'administrador',
    'Supervisa el estado técnico y la seguridad.'
)
ON DUPLICATE KEY UPDATE
    descripcion = VALUES(descripcion);

INSERT INTO hospitales (
    nombre,
    ciudad,
    provincia,
    comunidad_autonoma,
    email
) VALUES
(
    'Hospital La Fe',
    'Valencia',
    'Valencia',
    'Comunidad Valenciana',
    'contacto.lafe@infdemic.local'
),
(
    'Hospital Clinico',
    'Valencia',
    'Valencia',
    'Comunidad Valenciana',
    'contacto.clinico@infdemic.local'
),
(
    'Hospital General',
    'Valencia',
    'Valencia',
    'Comunidad Valenciana',
    'contacto.general@infdemic.local'
),
(
    'Centro de Investigacion INFDEMIC',
    'Valencia',
    'Valencia',
    'Comunidad Valenciana',
    'investigacion@infdemic.local'
)
ON DUPLICATE KEY UPDATE
    ciudad = VALUES(ciudad),
    provincia = VALUES(provincia),
    comunidad_autonoma = VALUES(comunidad_autonoma),
    email = VALUES(email);

INSERT INTO familias_bacterianas (
    nombre_familia
)
SELECT DISTINCT
    b.familia
FROM bacterias AS b
WHERE b.familia IS NOT NULL
  AND b.familia <> ''
ON DUPLICATE KEY UPDATE
    nombre_familia = VALUES(nombre_familia);

INSERT INTO antibioticos (
    nombre
)
SELECT DISTINCT
    r.antibiotico
FROM resistencias AS r
WHERE r.antibiotico IS NOT NULL
  AND r.antibiotico <> ''
ON DUPLICATE KEY UPDATE
    nombre = VALUES(nombre);

-- =========================================================
-- 5. RELACIONAR LOS DATOS ANTIGUOS CON EL MODELO NUEVO
-- =========================================================

UPDATE usuarios AS u
INNER JOIN roles AS r
    ON r.nombre_rol = u.rol
SET u.id_rol = r.id_rol
WHERE u.id_rol IS NULL;

UPDATE usuarios AS u
INNER JOIN hospitales AS h
    ON (
        (u.rol = 'medico' AND h.nombre = 'Hospital La Fe')
        OR
        (
            u.rol = 'investigador'
            AND h.nombre = 'Centro de Investigacion INFDEMIC'
        )
    )
SET u.id_hospital = h.id_hospital
WHERE u.id_hospital IS NULL
  AND u.rol IN ('medico', 'investigador');

UPDATE pacientes AS p
INNER JOIN casos_clinicos AS c
    ON c.esip = p.esip
INNER JOIN hospitales AS h
    ON h.nombre = c.hospital
SET p.id_hospital = h.id_hospital
WHERE p.id_hospital IS NULL;

UPDATE casos_clinicos AS c
INNER JOIN pacientes AS p
    ON p.esip = c.esip
SET c.id_paciente = p.id_paciente
WHERE c.id_paciente IS NULL;

UPDATE casos_clinicos AS c
INNER JOIN hospitales AS h
    ON h.nombre = c.hospital
SET c.id_hospital = h.id_hospital
WHERE c.id_hospital IS NULL;

UPDATE casos_clinicos
SET fecha_deteccion = fecha
WHERE fecha_deteccion IS NULL;

UPDATE bacterias AS b
INNER JOIN familias_bacterianas AS f
    ON f.nombre_familia = b.familia
SET b.id_familia = f.id_familia
WHERE b.id_familia IS NULL;

UPDATE resistencias AS r
INNER JOIN bacterias AS b
    ON b.nombre = r.bacteria
SET r.id_bacteria = b.id_bacteria
WHERE r.id_bacteria IS NULL;

UPDATE resistencias AS r
INNER JOIN antibioticos AS a
    ON a.nombre = r.antibiotico
SET r.id_antibiotico = a.id_antibiotico
WHERE r.id_antibiotico IS NULL;

UPDATE resistencias
SET fecha_registro = CURRENT_TIMESTAMP
WHERE fecha_registro IS NULL;

-- =========================================================
-- 6. TABLAS OPERATIVAS NUEVAS
-- =========================================================

CREATE TABLE IF NOT EXISTS auditoria (
    id_auditoria BIGINT AUTO_INCREMENT PRIMARY KEY,
    id_usuario INT NULL,
    accion VARCHAR(150) NOT NULL,
    tabla_afectada VARCHAR(100) NULL,
    registro_id INT NULL,
    fecha DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    descripcion TEXT NULL,
    ip_origen VARCHAR(45) NULL,
    INDEX idx_auditoria_usuario (id_usuario),
    INDEX idx_auditoria_fecha (fecha),
    CONSTRAINT fk_auditoria_usuario
        FOREIGN KEY (id_usuario)
        REFERENCES usuarios(id_usuario)
        ON UPDATE CASCADE
        ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS muestras (
    id_muestra INT AUTO_INCREMENT PRIMARY KEY,
    id_caso INT NOT NULL,
    tipo_muestra VARCHAR(100) NOT NULL,
    fecha_toma DATETIME NOT NULL,
    origen VARCHAR(150) NULL,
    observaciones TEXT NULL,
    UNIQUE KEY uq_muestra_demo (
        id_caso,
        tipo_muestra,
        fecha_toma
    ),
    INDEX idx_muestras_caso (id_caso),
    CONSTRAINT fk_muestras_caso
        FOREIGN KEY (id_caso)
        REFERENCES casos_clinicos(id_caso)
        ON UPDATE CASCADE
        ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS caso_bacteria (
    id_caso_bacteria INT AUTO_INCREMENT PRIMARY KEY,
    id_caso INT NOT NULL,
    id_bacteria INT NOT NULL,
    carga_bacteriana VARCHAR(100) NULL,
    observaciones TEXT NULL,
    UNIQUE KEY uq_caso_bacteria (
        id_caso,
        id_bacteria
    ),
    INDEX idx_caso_bacteria_caso (id_caso),
    INDEX idx_caso_bacteria_bacteria (id_bacteria),
    CONSTRAINT fk_caso_bacteria_caso
        FOREIGN KEY (id_caso)
        REFERENCES casos_clinicos(id_caso)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_caso_bacteria_bacteria
        FOREIGN KEY (id_bacteria)
        REFERENCES bacterias(id_bacteria)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS tratamientos (
    id_tratamiento INT AUTO_INCREMENT PRIMARY KEY,
    id_caso INT NOT NULL,
    id_antibiotico INT NOT NULL,
    dosis VARCHAR(100) NULL,
    frecuencia VARCHAR(100) NULL,
    fecha_inicio DATE NULL,
    fecha_fin DATE NULL,
    resultado VARCHAR(200) NULL,
    INDEX idx_tratamientos_caso (id_caso),
    INDEX idx_tratamientos_antibiotico (id_antibiotico),
    CONSTRAINT fk_tratamientos_caso
        FOREIGN KEY (id_caso)
        REFERENCES casos_clinicos(id_caso)
        ON UPDATE CASCADE
        ON DELETE CASCADE,
    CONSTRAINT fk_tratamientos_antibiotico
        FOREIGN KEY (id_antibiotico)
        REFERENCES antibioticos(id_antibiotico)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS alertas_epidemiologicas (
    id_alerta INT AUTO_INCREMENT PRIMARY KEY,
    id_caso INT NOT NULL,
    tipo_alerta VARCHAR(100) NOT NULL,
    descripcion TEXT NOT NULL,
    fecha_alerta DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    prioridad ENUM(
        'Baja',
        'Media',
        'Alta',
        'Critica'
    ) NOT NULL DEFAULT 'Media',
    activa BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE KEY uq_alerta_caso_tipo (
        id_caso,
        tipo_alerta
    ),
    INDEX idx_alertas_caso (id_caso),
    INDEX idx_alertas_fecha (fecha_alerta),
    CONSTRAINT fk_alertas_caso
        FOREIGN KEY (id_caso)
        REFERENCES casos_clinicos(id_caso)
        ON UPDATE CASCADE
        ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_unicode_ci;

-- =========================================================
-- 7. PASAR LOS CASOS EXISTENTES A LAS NUEVAS RELACIONES
-- =========================================================

INSERT IGNORE INTO caso_bacteria (
    id_caso,
    id_bacteria,
    carga_bacteriana,
    observaciones
)
SELECT
    c.id_caso,
    b.id_bacteria,
    'No indicada',
    'Relación creada a partir de los datos de la demo inicial.'
FROM casos_clinicos AS c
INNER JOIN bacterias AS b
    ON b.nombre = c.bacteria;

INSERT IGNORE INTO muestras (
    id_caso,
    tipo_muestra,
    fecha_toma,
    origen,
    observaciones
)
SELECT
    c.id_caso,
    'Muestra clinica',
    TIMESTAMP(c.fecha),
    c.hospital,
    'Muestra ficticia creada para ampliar el modelo de la demo.'
FROM casos_clinicos AS c;

INSERT IGNORE INTO alertas_epidemiologicas (
    id_caso,
    tipo_alerta,
    descripcion,
    fecha_alerta,
    prioridad
)
SELECT
    c.id_caso,
    'Caso de riesgo alto',
    CONCAT(
        'Caso ficticio con bacteria ',
        c.bacteria,
        ' y nivel de riesgo alto.'
    ),
    TIMESTAMP(c.fecha),
    'Alta'
FROM casos_clinicos AS c
WHERE c.riesgo = 'Alto';

-- =========================================================
-- 8. PROCEDIMIENTO AUXILIAR PARA CLAVES FORÁNEAS
-- =========================================================

DROP PROCEDURE IF EXISTS add_fk_if_missing;

DELIMITER $$

CREATE PROCEDURE add_fk_if_missing(
    IN p_tabla VARCHAR(64),
    IN p_restriccion VARCHAR(64),
    IN p_sql TEXT
)
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM information_schema.TABLE_CONSTRAINTS
        WHERE CONSTRAINT_SCHEMA = DATABASE()
          AND TABLE_NAME = p_tabla
          AND CONSTRAINT_NAME = p_restriccion
          AND CONSTRAINT_TYPE = 'FOREIGN KEY'
    ) THEN
        SET @sql_fk = p_sql;
        PREPARE sentencia_fk FROM @sql_fk;
        EXECUTE sentencia_fk;
        DEALLOCATE PREPARE sentencia_fk;
    END IF;
END$$

DELIMITER ;

CALL add_fk_if_missing(
    'usuarios',
    'fk_usuarios_rol_ampliada',
    'ALTER TABLE usuarios
     ADD CONSTRAINT fk_usuarios_rol_ampliada
     FOREIGN KEY (id_rol)
     REFERENCES roles(id_rol)
     ON UPDATE CASCADE
     ON DELETE SET NULL'
);

CALL add_fk_if_missing(
    'usuarios',
    'fk_usuarios_hospital_ampliada',
    'ALTER TABLE usuarios
     ADD CONSTRAINT fk_usuarios_hospital_ampliada
     FOREIGN KEY (id_hospital)
     REFERENCES hospitales(id_hospital)
     ON UPDATE CASCADE
     ON DELETE SET NULL'
);

CALL add_fk_if_missing(
    'pacientes',
    'fk_pacientes_hospital_ampliada',
    'ALTER TABLE pacientes
     ADD CONSTRAINT fk_pacientes_hospital_ampliada
     FOREIGN KEY (id_hospital)
     REFERENCES hospitales(id_hospital)
     ON UPDATE CASCADE
     ON DELETE SET NULL'
);

CALL add_fk_if_missing(
    'casos_clinicos',
    'fk_casos_paciente_ampliada',
    'ALTER TABLE casos_clinicos
     ADD CONSTRAINT fk_casos_paciente_ampliada
     FOREIGN KEY (id_paciente)
     REFERENCES pacientes(id_paciente)
     ON UPDATE CASCADE
     ON DELETE RESTRICT'
);

CALL add_fk_if_missing(
    'casos_clinicos',
    'fk_casos_hospital_ampliada',
    'ALTER TABLE casos_clinicos
     ADD CONSTRAINT fk_casos_hospital_ampliada
     FOREIGN KEY (id_hospital)
     REFERENCES hospitales(id_hospital)
     ON UPDATE CASCADE
     ON DELETE RESTRICT'
);

CALL add_fk_if_missing(
    'bacterias',
    'fk_bacterias_familia_ampliada',
    'ALTER TABLE bacterias
     ADD CONSTRAINT fk_bacterias_familia_ampliada
     FOREIGN KEY (id_familia)
     REFERENCES familias_bacterianas(id_familia)
     ON UPDATE CASCADE
     ON DELETE SET NULL'
);

CALL add_fk_if_missing(
    'resistencias',
    'fk_resistencias_bacteria_ampliada',
    'ALTER TABLE resistencias
     ADD CONSTRAINT fk_resistencias_bacteria_ampliada
     FOREIGN KEY (id_bacteria)
     REFERENCES bacterias(id_bacteria)
     ON UPDATE CASCADE
     ON DELETE SET NULL'
);

CALL add_fk_if_missing(
    'resistencias',
    'fk_resistencias_antibiotico_ampliada',
    'ALTER TABLE resistencias
     ADD CONSTRAINT fk_resistencias_antibiotico_ampliada
     FOREIGN KEY (id_antibiotico)
     REFERENCES antibioticos(id_antibiotico)
     ON UPDATE CASCADE
     ON DELETE SET NULL'
);

DROP PROCEDURE IF EXISTS add_fk_if_missing;


-- =========================================================
-- 9. TRIGGERS DE COMPATIBILIDAD CON EL BACKEND ACTUAL
-- =========================================================
-- El backend actual sigue insertando los campos antiguos:
-- usuarios.rol, bacterias.familia y resistencias.bacteria/antibiotico.
-- Estos triggers rellenan automáticamente las nuevas claves foráneas.

DROP TRIGGER IF EXISTS trg_usuarios_bi_ampliada;
DROP TRIGGER IF EXISTS trg_usuarios_bu_ampliada;
DROP TRIGGER IF EXISTS trg_bacterias_bi_ampliada;
DROP TRIGGER IF EXISTS trg_bacterias_bu_ampliada;
DROP TRIGGER IF EXISTS trg_resistencias_bi_ampliada;
DROP TRIGGER IF EXISTS trg_resistencias_bu_ampliada;

DELIMITER $$

CREATE TRIGGER trg_usuarios_bi_ampliada
BEFORE INSERT ON usuarios
FOR EACH ROW
BEGIN
    DECLARE v_id_rol INT DEFAULT NULL;

    SELECT id_rol
    INTO v_id_rol
    FROM roles
    WHERE nombre_rol = NEW.rol
    LIMIT 1;

    SET NEW.id_rol = v_id_rol;
END$$

CREATE TRIGGER trg_usuarios_bu_ampliada
BEFORE UPDATE ON usuarios
FOR EACH ROW
BEGIN
    DECLARE v_id_rol INT DEFAULT NULL;

    SELECT id_rol
    INTO v_id_rol
    FROM roles
    WHERE nombre_rol = NEW.rol
    LIMIT 1;

    SET NEW.id_rol = v_id_rol;
END$$

CREATE TRIGGER trg_bacterias_bi_ampliada
BEFORE INSERT ON bacterias
FOR EACH ROW
BEGIN
    DECLARE v_id_familia INT DEFAULT NULL;

    IF NEW.familia IS NOT NULL AND NEW.familia <> '' THEN
        INSERT INTO familias_bacterianas (
            nombre_familia
        ) VALUES (
            NEW.familia
        )
        ON DUPLICATE KEY UPDATE
            nombre_familia = VALUES(nombre_familia);

        SELECT id_familia
        INTO v_id_familia
        FROM familias_bacterianas
        WHERE nombre_familia = NEW.familia
        LIMIT 1;

        SET NEW.id_familia = v_id_familia;
    END IF;
END$$

CREATE TRIGGER trg_bacterias_bu_ampliada
BEFORE UPDATE ON bacterias
FOR EACH ROW
BEGIN
    DECLARE v_id_familia INT DEFAULT NULL;

    IF NEW.familia IS NOT NULL AND NEW.familia <> '' THEN
        INSERT INTO familias_bacterianas (
            nombre_familia
        ) VALUES (
            NEW.familia
        )
        ON DUPLICATE KEY UPDATE
            nombre_familia = VALUES(nombre_familia);

        SELECT id_familia
        INTO v_id_familia
        FROM familias_bacterianas
        WHERE nombre_familia = NEW.familia
        LIMIT 1;

        SET NEW.id_familia = v_id_familia;
    ELSE
        SET NEW.id_familia = NULL;
    END IF;
END$$

CREATE TRIGGER trg_resistencias_bi_ampliada
BEFORE INSERT ON resistencias
FOR EACH ROW
BEGIN
    DECLARE v_id_bacteria INT DEFAULT NULL;
    DECLARE v_id_antibiotico INT DEFAULT NULL;

    SELECT id_bacteria
    INTO v_id_bacteria
    FROM bacterias
    WHERE nombre = NEW.bacteria
    LIMIT 1;

    INSERT INTO antibioticos (
        nombre
    ) VALUES (
        NEW.antibiotico
    )
    ON DUPLICATE KEY UPDATE
        nombre = VALUES(nombre);

    SELECT id_antibiotico
    INTO v_id_antibiotico
    FROM antibioticos
    WHERE nombre = NEW.antibiotico
    LIMIT 1;

    SET NEW.id_bacteria = v_id_bacteria;
    SET NEW.id_antibiotico = v_id_antibiotico;

    IF NEW.fecha_registro IS NULL THEN
        SET NEW.fecha_registro = CURRENT_TIMESTAMP;
    END IF;
END$$

CREATE TRIGGER trg_resistencias_bu_ampliada
BEFORE UPDATE ON resistencias
FOR EACH ROW
BEGIN
    DECLARE v_id_bacteria INT DEFAULT NULL;
    DECLARE v_id_antibiotico INT DEFAULT NULL;

    SELECT id_bacteria
    INTO v_id_bacteria
    FROM bacterias
    WHERE nombre = NEW.bacteria
    LIMIT 1;

    INSERT INTO antibioticos (
        nombre
    ) VALUES (
        NEW.antibiotico
    )
    ON DUPLICATE KEY UPDATE
        nombre = VALUES(nombre);

    SELECT id_antibiotico
    INTO v_id_antibiotico
    FROM antibioticos
    WHERE nombre = NEW.antibiotico
    LIMIT 1;

    SET NEW.id_bacteria = v_id_bacteria;
    SET NEW.id_antibiotico = v_id_antibiotico;

    IF NEW.fecha_registro IS NULL THEN
        SET NEW.fecha_registro = CURRENT_TIMESTAMP;
    END IF;
END$$

DELIMITER ;

-- =========================================================
-- 10. VISTAS PARA CONSULTAR EL MODELO AMPLIADO
-- =========================================================

CREATE OR REPLACE VIEW vista_casos_ampliados AS
SELECT
    c.id_caso,
    p.esip,
    h.nombre AS hospital,
    c.diagnostico,
    b.nombre AS bacteria,
    c.riesgo,
    COALESCE(c.fecha_deteccion, c.fecha) AS fecha_deteccion,
    c.estado
FROM casos_clinicos AS c
INNER JOIN pacientes AS p
    ON p.id_paciente = c.id_paciente
LEFT JOIN hospitales AS h
    ON h.id_hospital = c.id_hospital
LEFT JOIN caso_bacteria AS cb
    ON cb.id_caso = c.id_caso
LEFT JOIN bacterias AS b
    ON b.id_bacteria = cb.id_bacteria;

CREATE OR REPLACE VIEW vista_resistencias_ampliadas AS
SELECT
    r.id_resistencia,
    b.nombre AS bacteria,
    f.nombre_familia AS familia,
    a.nombre AS antibiotico,
    a.grupo_farmacologico,
    r.nivel,
    r.fecha_registro
FROM resistencias AS r
LEFT JOIN bacterias AS b
    ON b.id_bacteria = r.id_bacteria
LEFT JOIN familias_bacterianas AS f
    ON f.id_familia = b.id_familia
LEFT JOIN antibioticos AS a
    ON a.id_antibiotico = r.id_antibiotico;

-- =========================================================
-- 11. COMPROBACIÓN FINAL
-- =========================================================

SELECT 'Ampliacion de la base de datos completada' AS resultado;

SHOW TABLES;

-- Base de datos de Red Social
USE red_social;

-- Desactiva el modo seguro
SET SQL_SAFE_UPDATES = 0;

-- Insertar datos de prueba
INSERT INTO usuarios (username, nombre, apellido, email, bio) VALUES
('mariag', 'María', 'González', 'maria@example.com', 'Amante de la tecnología'),
('crodriguez', 'Carlos', 'Rodríguez', 'carlos@example.com', 'Viajero y fotógrafo'),
('anamartinez', 'Ana', 'Martínez', 'ana@example.com', 'Desarrolladora de software'),
('psanchez', 'Pedro', 'Sánchez', 'pedro@example.com', 'Entusiasta del deporte');

INSERT INTO temas (nombre, descripcion) VALUES
('Tecnología', 'Noticias y avances tecnológicos'),
('Viajes', 'Guías y fotos de viajes'),
('Programación', 'Tips y tutoriales de código'),
('Deportes', 'Actualidad deportiva');

INSERT INTO publicaciones (titulo, contenido, usuario_id, tema_id) VALUES
('Mi nueva Laptop', 'Acabo de comprar una laptop para programar', 1, 1),
('Viaje a Japón', 'Increíble experiencia en Tokyo', 2, 2),
('Aprender SQL', 'Tutorial básico de bases de datos', 3, 3),
('Maratón el domingo', 'Preparándome para la carrera', 4, 4),
('Mejoras en IA', 'Lo que viene en inteligencia artificial', 1, 1),
('Equipo de camping', 'Lo esencial para ir de excursión', 2, 2);

INSERT INTO comentarios (publicacion_id, usuario_id, contenido) VALUES
(1, 2, '¡Qué buena pinta tiene!'),
(1, 3, '¿Qué modelo es?'),
(2, 1, '¡Wow! Japón es mi sueño'),
(3, 4, 'Me sirve mucho este post'),
(4, 2, '¡Ánimo con la carrera!');

INSERT INTO reacciones (usuario_id, publicacion_id, tipo_reaccion) VALUES
(1, 2, 'love'),
(2, 1, 'like'),
(3, 1, 'like'),
(4, 3, 'like'),
(2, 4, 'like');

-- CONSULTAS BÁSICAS

-- 1. Listar todas las publicaciones con su tema
SELECT p.titulo, p.fecha_publicacion, u.username, t.nombre AS tema
FROM publicaciones p
INNER JOIN usuarios u ON p.usuario_id = u.id
INNER JOIN temas t ON p.tema_id = t.id
ORDER BY p.fecha_publicacion DESC;

-- 2. Temas con pocas publicaciones (Análogo a stock bajo)
SELECT t.nombre, COUNT(p.id) AS total_publicaciones
FROM temas t
LEFT JOIN publicaciones p ON t.id = p.tema_id
GROUP BY t.id, t.nombre
HAVING total_publicaciones < 3
ORDER BY total_publicaciones ASC;

-- 3. Usuarios registrados recientemente
SELECT username, nombre, apellido, fecha_registro
FROM usuarios
WHERE fecha_registro >= DATE_SUB(CURRENT_TIMESTAMP, INTERVAL 1 MONTH)
ORDER BY fecha_registro DESC;

-- 4. Publicaciones con muchas reacciones (Análogo a pedidos de alto total)
SELECT p.id, p.titulo, u.username, COUNT(r.id) AS total_reacciones
FROM publicaciones p
INNER JOIN usuarios u ON p.usuario_id = u.id
INNER JOIN reacciones r ON p.id = r.publicacion_id
GROUP BY p.id, p.titulo, u.username
HAVING total_reacciones > 1
ORDER BY total_reacciones DESC;

-- CONSULTAS AVANZADAS

-- 5. Top 5 publicaciones con más comentarios
SELECT p.titulo, COUNT(c.id) AS total_comentarios
FROM publicaciones p
INNER JOIN comentarios c ON p.id = c.publicacion_id
GROUP BY p.id, p.titulo
ORDER BY total_comentarios DESC
LIMIT 5;

-- 6. Engagement por tema (Análogo a ingresos por categoría)
SELECT t.nombre AS tema,
       COUNT(DISTINCT p.id) AS total_posts,
       COUNT(r.id) AS total_reacciones,
       COUNT(c.id) AS total_comentarios
FROM temas t
LEFT JOIN publicaciones p ON t.id = p.tema_id
LEFT JOIN reacciones r ON p.id = r.publicacion_id
LEFT JOIN comentarios c ON p.id = c.publicacion_id
GROUP BY t.id, t.nombre
ORDER BY total_reacciones DESC, total_comentarios DESC;

-- 7. Usuarios más activos (Análogo a clientes con más pedidos)
SELECT u.username,
       COUNT(DISTINCT p.id) AS total_publicaciones,
       COUNT(DISTINCT c.id) AS total_comentarios
FROM usuarios u
LEFT JOIN publicaciones p ON u.id = p.usuario_id
LEFT JOIN comentarios c ON u.id = c.usuario_id
GROUP BY u.id, u.username
ORDER BY total_publicaciones DESC, total_comentarios DESC;

-- 8. Temas sin publicaciones todavía
SELECT t.nombre, t.descripcion
FROM temas t
LEFT JOIN publicaciones p ON t.id = p.tema_id
WHERE p.id IS NULL;

-- 9. Listado de publicaciones con sus comentarios (Análogo a detalles de pedido)
SELECT p.titulo,
       u.username AS autor,
       GROUP_CONCAT(CONCAT(cu.username, ': ', c.contenido) SEPARATOR ' | ') AS hilo_comentarios
FROM publicaciones p
INNER JOIN usuarios u ON p.usuario_id = u.id
LEFT JOIN comentarios c ON p.id = c.publicacion_id
LEFT JOIN usuarios cu ON c.usuario_id = cu.id
GROUP BY p.id, p.titulo, u.username
ORDER BY p.fecha_publicacion DESC;

-- 10. Reporte mensual de actividad
SELECT
  DATE_FORMAT(fecha_publicacion, '%Y-%m') AS mes,
  COUNT(*) AS total_publicaciones,
  COUNT(DISTINCT usuario_id) AS usuarios_activos
FROM publicaciones
GROUP BY DATE_FORMAT(fecha_publicacion, '%Y-%m')
ORDER BY mes DESC;

-- OPERACIONES DE MANIPULACIÓN

-- 11. Cambiar estado de una publicación
UPDATE publicaciones
SET activo = false
WHERE id = 1;

-- 12. Actualizar bio de un usuario
UPDATE usuarios
SET bio = 'Desarrolladora Senior y YouTuber'
WHERE username = 'anamartinez';

-- 13. Desactivar usuarios sin publicaciones
UPDATE usuarios
SET activo = false
WHERE id NOT IN (SELECT DISTINCT usuario_id FROM publicaciones);

-- 14. Insertar nueva interacción
INSERT INTO publicaciones (titulo, contenido, usuario_id, tema_id)
VALUES ('Nuevo framework', 'Probando las bondades de Svelte', 3, 3);

SET @nueva_pub_id = LAST_INSERT_ID();

INSERT INTO comentarios (publicacion_id, usuario_id, contenido)
VALUES (@nueva_pub_id, 1, '¡Svelte es genial!');

-- 15. Limpiar publicaciones muy antiguas
DELETE FROM reacciones WHERE publicacion_id IN (SELECT id FROM publicaciones WHERE fecha_publicacion < '2023-01-01');
DELETE FROM comentarios WHERE publicacion_id IN (SELECT id FROM publicaciones WHERE fecha_publicacion < '2023-01-01');
DELETE FROM publicaciones WHERE fecha_publicacion < '2023-01-01';

-- Activa el modo seguro
SET SQL_SAFE_UPDATES = 1;

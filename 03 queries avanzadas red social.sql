-- Sistema avanzado de análisis de Red Social
USE red_social;

-- Crear índices para optimización
CREATE INDEX idx_pub_fecha ON publicaciones(fecha_publicacion);
CREATE INDEX idx_pub_usuario ON publicaciones(usuario_id);
CREATE INDEX idx_comentarios_pub ON comentarios(publicacion_id);
CREATE INDEX idx_comentarios_usuario ON comentarios(usuario_id);
CREATE INDEX idx_reacciones_pub ON reacciones(publicacion_id);
CREATE INDEX idx_seguidores_seguido ON seguidores(seguido_id);
CREATE INDEX idx_usuarios_activo ON usuarios(activo);

-- 1. ANÁLISIS DE ACTIVIDAD POR PERÍODO
DELIMITER //

CREATE PROCEDURE analisis_actividad_periodo(
  IN fecha_inicio DATE,
  IN fecha_fin DATE
)
BEGIN
  SELECT
    'Resumen de Actividad' AS tipo,
    COUNT(DISTINCT p.id) AS posts_totales,
    COUNT(DISTINCT c.id) AS comentarios_totales,
    COUNT(DISTINCT r.id) AS reacciones_totales,
    COUNT(DISTINCT p.usuario_id) AS usuarios_autores_unicos
  FROM publicaciones p
  LEFT JOIN comentarios c ON p.id = c.publicacion_id
  LEFT JOIN reacciones r ON p.id = r.publicacion_id
  WHERE p.fecha_publicacion BETWEEN fecha_inicio AND fecha_fin
    AND p.activo = 1;
END //

DELIMITER ;

-- Uso
-- CALL analisis_actividad_periodo('2024-01-01', '2024-12-31');

-- 2. PUBLICACIONES MÁS VIRALES CON RENDIMIENTO
WITH EngagementStats AS (
    SELECT
        pub.id,
        (COUNT(DISTINCT c.id) * 2 + COUNT(DISTINCT r.id)) AS puntos_engagement,
        AVG((COUNT(DISTINCT c.id) * 2 + COUNT(DISTINCT r.id))) OVER() AS promedio_global
    FROM publicaciones pub
    LEFT JOIN comentarios c ON pub.id = c.publicacion_id
    LEFT JOIN reacciones r ON pub.id = r.publicacion_id
    GROUP BY pub.id
)
SELECT
    p.titulo,
    u.username,
    e.puntos_engagement,
    CASE
        WHEN e.puntos_engagement > e.promedio_global THEN 'Viral'
        WHEN e.puntos_engagement > (e.promedio_global * 0.5) THEN 'Interesante'
        ELSE 'Normal'
    END AS nivel_impacto
FROM publicaciones p
JOIN usuarios u ON p.usuario_id = u.id
JOIN EngagementStats e ON p.id = e.id
ORDER BY e.puntos_engagement DESC;

-- 3. SEGMENTACIÓN DE USUARIOS POR ACTIVIDAD
SELECT
  segmento_usuario,
  COUNT(*) AS cantidad_usuarios,
  AVG(total_interacciones) AS interacciones_promedio_segmento
FROM (
  SELECT
    u.id,
    ( COALESCE(p_count.total, 0) + COALESCE(c_count.total, 0) + COALESCE(r_count.total, 0) ) AS total_interacciones,
    CASE
      WHEN ( COALESCE(p_count.total, 0) + COALESCE(c_count.total, 0) + COALESCE(r_count.total, 0) ) > 50 THEN 'Influencer'
      WHEN ( COALESCE(p_count.total, 0) + COALESCE(c_count.total, 0) + COALESCE(r_count.total, 0) ) > 20 THEN 'Activo'
      WHEN ( COALESCE(p_count.total, 0) + COALESCE(c_count.total, 0) + COALESCE(r_count.total, 0) ) > 5 THEN 'Participativo'
      ELSE 'Observador'
    END AS segmento_usuario
  FROM usuarios u
  LEFT JOIN (SELECT usuario_id, COUNT(*) as total FROM publicaciones GROUP BY usuario_id) p_count ON u.id = p_count.usuario_id
  LEFT JOIN (SELECT usuario_id, COUNT(*) as total FROM comentarios GROUP BY usuario_id) c_count ON u.id = c_count.usuario_id
  LEFT JOIN (SELECT usuario_id, COUNT(*) as total FROM reacciones GROUP BY usuario_id) r_count ON u.id = r_count.usuario_id
) actividad_calculada
GROUP BY segmento_usuario
ORDER BY cantidad_usuarios DESC;

-- 4. REPORTE DE TEMAS CON REGLAS (LIMITES)
SELECT
  t.nombre AS tema,
  COUNT(p.id) AS posts_activos,
  COUNT(DISTINCT p.usuario_id) AS autores_distintos,
  COUNT(c.id) AS total_comentarios
FROM temas t
JOIN publicaciones p ON t.id = p.tema_id
LEFT JOIN comentarios c ON p.id = c.publicacion_id
WHERE p.activo = 1
GROUP BY t.id, t.nombre
HAVING COUNT(p.id) >= 1     -- Solo temas con al menos 1 post
ORDER BY total_comentarios DESC;

-- 5. TENDENCIAS MENSUALES
SELECT
  DATE_FORMAT(p.fecha_publicacion, '%Y-%m') AS mes,
  COUNT(p.id) AS posts_mes,
  COUNT(r.id) AS reacciones_mes,
  AVG(COUNT(p.id)) OVER (
    ORDER BY DATE_FORMAT(p.fecha_publicacion, '%Y-%m')
    ROWS 2 PRECEDING
  ) AS promedio_movil_3_meses
FROM publicaciones p
LEFT JOIN reacciones r ON p.id = r.publicacion_id
WHERE p.activo = 1
GROUP BY DATE_FORMAT(p.fecha_publicacion, '%Y-%m')
ORDER BY mes;

-- 6. SISTEMA DE RECOMENDACIÓN DE TEMAS
-- Recomendar temas basados en lo que otros usuarios que siguen los mismos temas están publicando
SELECT
  t.nombre AS tema_recomendado,
  COUNT(*) AS relevancia
FROM temas t
JOIN publicaciones p ON t.id = p.tema_id
WHERE t.id NOT IN (
    SELECT DISTINCT tema_id FROM publicaciones WHERE usuario_id = 1 -- Temas donde el usuario NO ha publicado
)
GROUP BY t.id, t.nombre
ORDER BY relevancia DESC
LIMIT 5;

-- 7. SISTEMA DE TRANSACCIONES ROBUSTAS
DELIMITER //

-- Procedimiento: Publicar con reacción inicial
CREATE PROCEDURE publicar_con_auto_like(
  IN p_usuario_id INT,
  IN p_titulo VARCHAR(200),
  IN p_contenido TEXT,
  IN p_tema_id INT
)
BEGIN
  DECLARE v_pub_id INT;

  -- Handler para errores
  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;

  -- Insertar publicación
  INSERT INTO publicaciones (titulo, contenido, usuario_id, tema_id)
  VALUES (p_titulo, p_contenido, p_usuario_id, p_tema_id);

  SET v_pub_id = LAST_INSERT_ID();

  -- Auto-reacción del autor
  INSERT INTO reacciones (usuario_id, publicacion_id, tipo_reaccion)
  VALUES (p_usuario_id, v_pub_id, 'like');
  COMMIT;

  -- Retornar la nueva publicación
  SELECT * FROM publicaciones WHERE id = v_pub_id;
END //

-- Procedimiento: Publicación con comentario de bienvenida
CREATE PROCEDURE publicar_con_bienvenida(
  IN p_usuario_id INT,
  IN p_titulo VARCHAR(200),
  IN p_contenido TEXT,
  IN p_tema_id INT,
  IN p_comentario_bienvenida TEXT
)
BEGIN
  DECLARE v_pub_id INT;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    RESIGNAL;
  END;

  START TRANSACTION;
  -- 1. Insertar post
  INSERT INTO publicaciones (titulo, contenido, usuario_id, tema_id)
  VALUES (p_titulo, p_contenido, p_usuario_id, p_tema_id);

  SET v_pub_id = LAST_INSERT_ID();

  -- 2. Insertar comentario inicial
  INSERT INTO comentarios (publicacion_id, usuario_id, contenido)
  VALUES (v_pub_id, p_usuario_id, p_comentario_bienvenida);

  COMMIT;

  SELECT p.*, c.contenido as primer_comentario
  FROM publicaciones p
  JOIN comentarios c ON p.id = c.publicacion_id
  WHERE p.id = v_pub_id;
END //

DELIMITER ;

-- 8. REPORTES DE ENGAGEMENT AVANZADOS
SELECT
    u.username,
    COALESCE(SUM(v.puntos_engagement), 0) as engagement_total,
    RANK() OVER (ORDER BY SUM(v.puntos_engagement) DESC) as ranking_posicion,
    PERCENT_RANK() OVER (ORDER BY SUM(v.puntos_engagement) ASC) * 100 as percentil_popularidad
FROM usuarios u
LEFT JOIN publicaciones p ON u.id = p.usuario_id
LEFT JOIN (
    SELECT
        pub.id,
        (COUNT(DISTINCT c.id) * 2 + COUNT(DISTINCT r.id)) AS puntos_engagement
    FROM publicaciones pub
    LEFT JOIN comentarios c ON pub.id = c.publicacion_id
    LEFT JOIN reacciones r ON pub.id = r.publicacion_id
    GROUP BY pub.id
) v ON p.id = v.id
GROUP BY u.id, u.username;

-- Crecimiento de publicaciones mes a mes con LAG()
SELECT
    DATE_FORMAT(fecha_publicacion, '%Y-%m') AS mes,
    COUNT(*) as total_posts,
    LAG(COUNT(*)) OVER (ORDER BY DATE_FORMAT(fecha_publicacion, '%Y-%m')) as mes_anterior,
    (COUNT(*) - LAG(COUNT(*)) OVER (ORDER BY DATE_FORMAT(fecha_publicacion, '%Y-%m'))) as diferencia_neta
FROM publicaciones
WHERE activo = 1
GROUP BY DATE_FORMAT(fecha_publicacion, '%Y-%m')
ORDER BY mes;

-- 9. OPTIMIZACIÓN Y EXPLICACIÓN
EXPLAIN SELECT
  u.username,
  COUNT(p.id) AS total_posts,
  COUNT(s.seguidor_id) AS seguidores
FROM usuarios u
LEFT JOIN publicaciones p ON u.id = p.usuario_id
LEFT JOIN seguidores s ON u.id = s.seguido_id
WHERE u.activo = 1
GROUP BY u.id, u.username
ORDER BY seguidores DESC;

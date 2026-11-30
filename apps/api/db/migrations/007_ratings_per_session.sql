-- Quitar la calificación por alumno y tutor
DROP TRIGGER IF EXISTS trg_refresh_tutor_rating ON tutor_ratings;
DROP TABLE IF EXISTS tutor_ratings;

-- El promedio del tutor sale de las calificaciones por sesión
CREATE OR REPLACE FUNCTION refresh_tutor_rating() RETURNS trigger AS $$
DECLARE
  target INTEGER;
BEGIN
  SELECT a.tutor_id INTO target
  FROM bookings b JOIN availability a ON a.id = b.availability_id
  WHERE b.id = COALESCE(NEW.booking_id, OLD.booking_id);

  IF target IS NULL THEN RETURN NULL; END IF;

  UPDATE advisor_profiles p SET
    rating_avg = (SELECT round(avg(r.rating)::numeric, 1)
                  FROM session_reviews r
                  JOIN bookings b ON b.id = r.booking_id
                  JOIN availability a ON a.id = b.availability_id
                  WHERE a.tutor_id = target),
    rating_count = (SELECT count(*)
                  FROM session_reviews r
                  JOIN bookings b ON b.id = r.booking_id
                  JOIN availability a ON a.id = b.availability_id
                  WHERE a.tutor_id = target)
  WHERE p.user_id = target;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_refresh_tutor_rating
  AFTER INSERT OR UPDATE OR DELETE ON session_reviews
  FOR EACH ROW EXECUTE FUNCTION refresh_tutor_rating();

-- Recalcular los promedios que ya existen
UPDATE advisor_profiles p SET
  rating_avg = (SELECT round(avg(r.rating)::numeric, 1)
                FROM session_reviews r
                JOIN bookings b ON b.id = r.booking_id
                JOIN availability a ON a.id = b.availability_id
                WHERE a.tutor_id = p.user_id),
  rating_count = (SELECT count(*)
                FROM session_reviews r
                JOIN bookings b ON b.id = r.booking_id
                JOIN availability a ON a.id = b.availability_id
                WHERE a.tutor_id = p.user_id);
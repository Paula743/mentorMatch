-- Hora que el tutor agrega solo para una semana concreta (no está en su horario semanal fijo).
-- La sincronización automática no debe cerrarla.
ALTER TABLE availability ADD COLUMN IF NOT EXISTS extra BOOLEAN NOT NULL DEFAULT false;

import type { Session } from "~/types/student";
export const CANCEL_NOTICE_MINUTES = 30;

export type SessionState = "UPCOMING" | "COMPLETED" | "CANCELLED";

//estado de la sesión
export function sessionState(s: Session): SessionState {
  if (s.status === "CANCELLED") return "CANCELLED";
  return new Date(s.ends_at) < new Date() ? "COMPLETED" : "UPCOMING";
}

//convierte la diferencia entre el inicio y el ahora en minutos
// solo se puede si faltan MÁS de 30 minutos (igual que el API)
export function canCancel(s: Session): boolean {
  if (sessionState(s) !== "UPCOMING") return false;
  return (new Date(s.starts_at).getTime() - Date.now()) / 60000 > CANCEL_NOTICE_MINUTES;
}

//solo permite calificar sesiones completas
export function canRate(s: Session): boolean {
  return sessionState(s) === "COMPLETED" && s.rating === null;
}

export function hasProposal(s: Session): boolean {
  return sessionState(s) === "UPCOMING" && s.proposal_id !== null && s.proposal_starts_at !== null;
}

// La materia puede ser nula si alguien la borró después de reservar
export const subjectLabel = (s: Session) => s.subject_name ?? "Asesoría";
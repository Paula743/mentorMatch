export interface Slot {
  id: number;
  starts_at: string;
  ends_at: string;
}

export interface Subject {
  id: number;
  name: string;
}

export interface Tutor {
  id: number;
  full_name: string;
  career_name: string;
  bio: string;
  subjects: Subject[];
  avg_rating: number | null;
  rating_count: number;
  open_slots: number;
  next_slots: Slot[];
}

export interface Session {
  id: number;
  status: "CONFIRMED" | "CANCELLED";
  cancelled_by: "STUDENT" | "TUTOR" | null;
  cancel_reason: string | null;
  starts_at: string;
  ends_at: string;
  tutor_id: number;
  tutor_name: string;
  subject_name: string | null;
  rating: number | null;
  proposal_id: number | null;
  proposal_starts_at: string | null;
  proposal_ends_at: string | null;
  proposal_message: string | null;
}
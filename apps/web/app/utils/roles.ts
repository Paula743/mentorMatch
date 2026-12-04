const HOME: Record<string, string> = {
  ADMIN: "/admin",
  STUDENT: "/alumno",
  ADVISOR: "/tutor",
};

export const homeFor = (role?: string | null) => HOME[role ?? ""] ?? "/login";
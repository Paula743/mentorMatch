<script setup lang="ts">
const auth = useAuthStore();

const links = [
  { to: "/tutor", label: "Inicio" },
  { to: "/tutor/disponibilidad", label: "Disponibilidad de horarios" },
  { to: "/tutor/agendadas", label: "Asesorías agendadas" },
  { to: "/tutor/pasadas", label: "Asesorías pasadas" },
];

// "Editar perfil" se habilita cuando el administrador acepta al tutor
const profile = computed(() => ({
  to: "/tutor/perfil",
  label: "Editar perfil",
  enabled: auth.user?.status === "APPROVED",
  hint: "Se habilita cuando un administrador apruebe tu cuenta.",
}));
</script>

<template>
  <div class="flex min-h-screen bg-gray-50">
    <SideNav :links="links" :profile="profile" />
    <main class="flex-1 overflow-x-auto p-8"><slot /></main>
  </div>
</template>

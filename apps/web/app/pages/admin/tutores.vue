<script setup lang="ts">
definePageMeta({ layout: "admin", middleware: "role", roles: ["ADMIN"] });
</script>

<template>
  <UsersCrud role="ADVISOR" title="Tutores" singular="tutor" />
</template>
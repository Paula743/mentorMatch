<script setup lang="ts">
import type { Session } from "~/types/student";

const props = defineProps<{ session: Session; busy?: boolean }>();
defineEmits<{
  details: [s: Session];
  cancel: [s: Session];
  rate: [s: Session];
  accept: [s: Session];
  reject: [s: Session];
}>();

const state = computed(() => sessionState(props.session));
const parts = computed(() => dateParts(props.session.starts_at));
const cancellable = computed(() => canCancel(props.session));
const rateable = computed(() => canRate(props.session));
const proposal = computed(() => hasProposal(props.session));

const boxCls = computed(() => ({
  UPCOMING: "bg-brand-50 text-brand-700",
  COMPLETED: "bg-slate-100 text-slate-600",
  CANCELLED: "bg-red-50 text-red-600",
}[state.value]));
</script>

<template>
  <article class="rounded-2xl bg-white p-4 shadow-sm ring-1 ring-slate-200">
    <div class="flex flex-col gap-4 sm:flex-row sm:items-center">
      <div class="grid w-16 shrink-0 place-items-center rounded-xl py-2 text-center" :class="boxCls">
        <span class="text-[11px] font-bold">{{ parts.weekday }}</span>
        <span class="text-2xl font-bold leading-none">{{ parts.day }}</span>
        <span class="text-[11px] font-semibold">{{ parts.time }}</span>
      </div>

      <div class="min-w-0 flex-1">
        <div class="flex flex-wrap items-center gap-2">
          <h3 class="font-semibold">{{ subjectLabel(session) }}</h3>
          <StatusBadge :state="state" />
          <span v-if="session.rating !== null" class="text-xs font-semibold text-amber-600">
            ★ {{ session.rating }}/5
          </span>
          <span v-if="state === 'CANCELLED' && session.cancelled_by === 'TUTOR'" class="text-xs text-muted">
            Cancelada por el tutor
          </span>
        </div>
        <p class="mt-0.5 text-sm text-muted">
          Tutor: <span class="font-medium text-slate-700">{{ session.tutor_name }}</span>
        </p>
      </div>

      <div class="flex flex-wrap gap-2">
        <button
          type="button"
          class="rounded-lg px-3 py-2 text-sm font-medium ring-1 ring-slate-200 hover:bg-slate-50"
          @click="$emit('details', session)"
        >
          Detalles
        </button>
        <button
          v-if="state === 'UPCOMING'"
          type="button"
          class="rounded-lg bg-red-50 px-3 py-2 text-sm font-medium text-red-700 hover:bg-red-100 disabled:cursor-not-allowed disabled:opacity-50"
          :disabled="!cancellable || busy"
          :title="cancellable ? '' : 'Solo se puede cancelar con 30 minutos de anticipación'"
          @click="$emit('cancel', session)"
        >
          Cancelar
        </button>
        <button
          v-if="rateable"
          type="button"
          class="rounded-lg bg-brand-600 px-3 py-2 text-sm font-semibold text-white hover:bg-brand-700 disabled:opacity-50"
          :disabled="busy"
          @click="$emit('rate', session)"
        >
          Calificar tutor
        </button>
      </div>
    </div>

    <div v-if="proposal" class="mt-4 rounded-xl bg-amber-50 p-3 ring-1 ring-amber-200">
      <p class="text-sm font-semibold text-amber-800">Tu tutor propone cambiar el horario</p>
      <p class="mt-0.5 text-sm text-amber-900">
        Nuevo horario: {{ formatRange(session.proposal_starts_at!, session.proposal_ends_at!) }}
      </p>
      <p v-if="session.proposal_message" class="mt-1 text-sm italic text-amber-900">
        “{{ session.proposal_message }}”
      </p>
      <div class="mt-3 flex gap-2">
        <button
          type="button"
          class="rounded-lg bg-brand-600 px-3 py-1.5 text-sm font-semibold text-white hover:bg-brand-700 disabled:opacity-50"
          :disabled="busy"
          @click="$emit('accept', session)"
        >
          Aceptar cambio
        </button>
        <button
          type="button"
          class="rounded-lg bg-white px-3 py-1.5 text-sm font-medium ring-1 ring-amber-300 hover:bg-amber-100 disabled:opacity-50"
          :disabled="busy"
          @click="$emit('reject', session)"
        >
          Mantener horario actual
        </button>
      </div>
    </div>
  </article>
</template>
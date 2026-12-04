<script setup lang="ts">
definePageMeta({ layout: "professor", middleware: "role", roles: ["ADVISOR"] });

type Availability = {
  week_start: string; week_offset: number; now: { date: string; hour: number };
  first_hour: number; last_hour: number;
  template: { weekday: number; hour: number }[];
  booked: { date: string; hour: number }[];
  blocked: { date: string; hour: number }[];
  open: { date: string; hour: number }[];
};

const api = useApi();
const { data, refresh } = await useAsyncData("tutor-availability", async () => (await api<{ data: Availability }>("/api/tutors/me/availability")).data);

// Pestaña: "current" = esta semana (horario fijo semanal), "next" = solo la próxima semana
const tab = ref<"current" | "next">("current");
const { data: nextData, refresh: refreshNext } = await useAsyncData("tutor-availability-next", async () =>
  (await api<{ data: Availability }>("/api/tutors/me/availability", { query: { week: "next" } })).data);

const selected = ref<Set<string>>(new Set());
const dirty = ref(false);
const saving = ref(false);
const saved = ref(false);
const error = ref("");

const key = (weekday: number, hour: number) => `${weekday}-${hour}`;
function load() {
  selected.value = new Set((data.value?.template ?? []).map((t) => key(t.weekday, t.hour)));
  dirty.value = false;
}
load();

const hours = computed(() => {
  const a = data.value;
  if (!a) return [];
  return Array.from({ length: a.last_hour - a.first_hour + 1 }, (_, i) => a.first_hour + i);
});

// Fecha (YYYY-MM-DD) de cada día de una semana, sumando días a partir del lunes
function weekDays(start?: string) {
  if (!start) return [];
  const [y, m, d] = start.split("-").map(Number) as [number, number, number];
  return WEEKDAYS.map((label, i) => {
    const dt = new Date(Date.UTC(y, m - 1, d + i));
    return { weekday: i + 1, label, date: dt.toISOString().slice(0, 10), day: dt.getUTCDate(), month: dt.getUTCMonth() };
  });
}
const days = computed(() => weekDays(data.value?.week_start));
const nextDays = computed(() => weekDays(nextData.value?.week_start));
const rangeLabel = (list: ReturnType<typeof weekDays>) => {
  if (!list.length) return "";
  const f = list[0]!, l = list[6]!;
  const mes = (m: number) => ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"][m];
  return `${f.day} ${mes(f.month)} – ${l.day} ${mes(l.month)}`;
};

type CellState = "open" | "closed" | "booked" | "blocked" | "past";
function stateOf(weekday: number, date: string, hour: number): CellState {
  const a = data.value!;
  if (date < a.now.date || (date === a.now.date && hour <= a.now.hour)) return "past";
  if (a.booked.some((b) => b.date === date && b.hour === hour)) return "booked";
  if (a.blocked.some((b) => b.date === date && b.hour === hour)) return "blocked";
  return selected.value.has(key(weekday, hour)) ? "open" : "closed";
}

function toggle(weekday: number, date: string, hour: number) {
  const st = stateOf(weekday, date, hour);
  if (st === "past" || st === "booked" || st === "blocked") return;
  const next = new Set(selected.value);
  const k = key(weekday, hour);
  next.has(k) ? next.delete(k) : next.add(k);
  selected.value = next;
  dirty.value = true;
  saved.value = false;
}

const classes: Record<CellState, string> = {
  open: "bg-green-100 text-green-800 hover:bg-green-200",
  closed: "bg-gray-50 text-gray-400 hover:bg-gray-100",
  booked: "bg-blue-100 text-blue-800 cursor-not-allowed",
  blocked: "bg-red-50 text-red-400 cursor-not-allowed",
  past: "bg-gray-100 text-gray-300 cursor-not-allowed",
};
const symbols: Record<CellState, string> = { open: "Libre", closed: "—", booked: "Agendada", blocked: "Cancelada", past: "" };

async function save() {
  error.value = "";
  saving.value = true;
  try {
    const slots = [...selected.value].map((k) => {
      const [weekday, hour] = k.split("-").map(Number);
      return { weekday, hour };
    });
    await api("/api/tutors/me/availability", { method: "PUT", body: { slots } });
    await refresh();
    load();
    saved.value = true;
  } catch (e: any) {
    error.value = apiError(e);
  } finally {
    saving.value = false;
  }
}

/* ---------- Próxima semana: se edita solo esa semana, el horario fijo no cambia ---------- */
const nextSelected = ref<Set<string>>(new Set());
const nextDirty = ref(false);
const nextSaving = ref(false);
const nextSaved = ref("");
const nextError = ref("");

const dkey = (date: string, hour: number) => `${date}|${hour}`;
function loadNext() {
  nextSelected.value = new Set((nextData.value?.open ?? []).map((o) => dkey(o.date, o.hour)));
  nextDirty.value = false;
}
loadNext();

type NextState = "open" | "closed" | "booked";
function nextStateOf(date: string, hour: number): NextState {
  if (nextData.value?.booked.some((b) => b.date === date && b.hour === hour)) return "booked";
  return nextSelected.value.has(dkey(date, hour)) ? "open" : "closed";
}
function toggleNext(date: string, hour: number) {
  if (nextStateOf(date, hour) === "booked") return;
  const set = new Set(nextSelected.value);
  const k = dkey(date, hour);
  set.has(k) ? set.delete(k) : set.add(k);
  nextSelected.value = set;
  nextDirty.value = true;
  nextSaved.value = "";
}
const nextClasses: Record<NextState, string> = {
  open: "bg-green-100 text-green-800 hover:bg-green-200",
  closed: "bg-gray-50 text-gray-400 hover:bg-gray-100",
  booked: "bg-blue-100 text-blue-800 cursor-not-allowed",
};
const nextSymbols: Record<NextState, string> = { open: "Libre", closed: "—", booked: "Agendada" };

async function saveNext() {
  nextError.value = "";
  nextSaving.value = true;
  try {
    const slots = [...nextSelected.value].map((k) => {
      const [date, hour] = k.split("|");
      return { date, hour: Number(hour) };
    });
    await api("/api/tutors/me/availability/next-week", { method: "PUT", body: { slots } });
    await Promise.all([refreshNext(), refresh()]);
    loadNext();
    nextSaved.value = "Horarios de la próxima semana guardados. Tu horario fijo no cambió.";
  } catch (e: any) {
    nextError.value = apiError(e);
  } finally {
    nextSaving.value = false;
  }
}
async function resetNext() {
  nextError.value = "";
  nextSaving.value = true;
  try {
    await api("/api/tutors/me/availability/next-week", { method: "DELETE" });
    await Promise.all([refreshNext(), refresh()]);
    loadNext();
    nextSaved.value = "La próxima semana volvió a tu horario fijo.";
  } catch (e: any) {
    nextError.value = apiError(e);
  } finally {
    nextSaving.value = false;
  }
}
</script>

<template>
  <div>
    <h1 class="mb-4 text-2xl font-bold">Disponibilidad de horarios</h1>
    <div class="mb-5 flex gap-2 border-b">
      <button
        type="button" class="-mb-px border-b-2 px-4 py-2 text-sm font-medium"
        :class="tab === 'current' ? 'border-blue-600 text-blue-700' : 'border-transparent text-gray-500 hover:text-gray-700'"
        @click="tab = 'current'"
      >Esta semana <span class="text-xs font-normal">({{ rangeLabel(days) }})</span></button>
      <button
        type="button" class="-mb-px border-b-2 px-4 py-2 text-sm font-medium"
        :class="tab === 'next' ? 'border-blue-600 text-blue-700' : 'border-transparent text-gray-500 hover:text-gray-700'"
        @click="tab = 'next'"
      >Próxima semana <span class="text-xs font-normal">({{ rangeLabel(nextDays) }})</span></button>
    </div>

    <!-- Próxima semana -->
    <div v-if="tab === 'next'">
      <div class="mb-2 flex flex-wrap items-center justify-between gap-3">
        <p class="max-w-2xl text-sm text-gray-600">
          Aquí ves y editas solo los horarios de la próxima semana. Los cambios no modifican tu horario fijo de las
          demás semanas. Las asesorías ya agendadas no se pueden quitar desde aquí: cancélalas en «Asesorías agendadas».
        </p>
        <div class="flex items-center gap-3">
          <button class="rounded border px-4 py-2 hover:bg-gray-50 disabled:opacity-50" :disabled="nextSaving" @click="resetNext">Volver a mi horario fijo</button>
          <button v-if="nextDirty" class="rounded border px-4 py-2 hover:bg-gray-50" @click="loadNext">Descartar</button>
          <button
            class="rounded bg-blue-600 px-4 py-2 text-white hover:bg-blue-700 disabled:opacity-50"
            :disabled="!nextDirty || nextSaving" @click="saveNext"
          >{{ nextSaving ? "Guardando..." : "Guardar próxima semana" }}</button>
        </div>
      </div>
      <p v-if="nextError" class="mb-3 text-sm text-red-600">{{ nextError }}</p>
      <p v-if="nextSaved" class="mb-3 text-sm text-green-700">{{ nextSaved }}</p>
      <div class="mb-3 flex flex-wrap gap-4 text-xs text-gray-600">
        <span class="flex items-center gap-1"><i class="size-3 rounded bg-green-100 ring-1 ring-green-300" /> Libre</span>
        <span class="flex items-center gap-1"><i class="size-3 rounded bg-gray-50 ring-1 ring-gray-300" /> No disponible</span>
        <span class="flex items-center gap-1"><i class="size-3 rounded bg-blue-100 ring-1 ring-blue-300" /> Asesoría agendada</span>
      </div>
      <div v-if="nextData" class="overflow-x-auto rounded-lg bg-white shadow">
        <table class="w-full min-w-[720px] border-collapse text-center text-xs">
          <thead class="bg-gray-100 text-sm text-gray-600">
            <tr>
              <th class="w-16 p-2">Hora</th>
              <th v-for="d in nextDays" :key="d.weekday" class="p-2">
                {{ d.label }}
                <span class="block text-xs font-normal text-gray-500">{{ d.day }}</span>
              </th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="h in hours" :key="h" class="border-t">
              <th class="p-2 text-xs font-medium text-gray-500">{{ hourLabel(h) }}</th>
              <td v-for="d in nextDays" :key="d.weekday" class="p-1">
                <button
                  type="button"
                  class="h-8 w-full rounded text-xs font-medium transition"
                  :class="nextClasses[nextStateOf(d.date, h)]"
                  :disabled="nextStateOf(d.date, h) === 'booked'"
                  :aria-label="`${d.label} ${d.day} ${hourLabel(h)}`"
                  @click="toggleNext(d.date, h)"
                >{{ nextSymbols[nextStateOf(d.date, h)] }}</button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- Esta semana (horario fijo) -->
    <div v-show="tab === 'current'">
    <div class="mb-2 flex items-center justify-end">
      <div class="flex items-center gap-3">
        <button v-if="dirty" class="rounded border px-4 py-2 hover:bg-gray-50" @click="load">Descartar</button>
        <button
          class="rounded bg-blue-600 px-4 py-2 text-white hover:bg-blue-700 disabled:opacity-50"
          :disabled="!dirty || saving" @click="save"
        >{{ saving ? "Guardando..." : "Guardar horarios" }}</button>
      </div>
    </div>
    <p class="mb-4 text-sm text-gray-600">
      Haz clic en las horas en que puedes dar asesorías esta semana (cada bloque dura 1 hora). Si no los cambias,
      tus horarios se mantienen igual la semana siguiente. Las asesorías ya agendadas no se pierden al quitar una hora.
    </p>

    <p v-if="error" class="mb-3 text-sm text-red-600">{{ error }}</p>
    <p v-if="saved" class="mb-3 text-sm text-green-700">Horarios guardados. Los alumnos ya ven tu nueva disponibilidad.</p>

    <div class="mb-3 flex flex-wrap gap-4 text-xs text-gray-600">
      <span class="flex items-center gap-1"><i class="size-3 rounded bg-green-100 ring-1 ring-green-300" /> Libre</span>
      <span class="flex items-center gap-1"><i class="size-3 rounded bg-gray-50 ring-1 ring-gray-300" /> No disponible</span>
      <span class="flex items-center gap-1"><i class="size-3 rounded bg-blue-100 ring-1 ring-blue-300" /> Asesoría agendada</span>
      <span class="flex items-center gap-1"><i class="size-3 rounded bg-red-50 ring-1 ring-red-300" /> Cancelada por ti (bloqueada)</span>
    </div>

    <div v-if="data" class="overflow-x-auto rounded-lg bg-white shadow">
      <table class="w-full min-w-[720px] border-collapse text-center text-xs">
        <thead class="bg-gray-100 text-sm text-gray-600">
          <tr>
            <th class="w-16 p-2">Hora</th>
            <th v-for="d in days" :key="d.weekday" class="p-2">
              {{ d.label }}
              <span class="block text-xs font-normal text-gray-500">{{ d.day }}</span>
            </th>
          </tr>
        </thead>
        <tbody>
          <tr v-for="h in hours" :key="h" class="border-t">
            <th class="p-2 text-xs font-medium text-gray-500">{{ hourLabel(h) }}</th>
            <td v-for="d in days" :key="d.weekday" class="p-1">
              <button
                type="button"
                class="h-8 w-full rounded text-xs font-medium transition"
                :class="classes[stateOf(d.weekday, d.date, h)]"
                :disabled="['past', 'booked', 'blocked'].includes(stateOf(d.weekday, d.date, h))"
                :aria-label="`${d.label} ${hourLabel(h)}`"
                @click="toggle(d.weekday, d.date, h)"
              >{{ symbols[stateOf(d.weekday, d.date, h)] }}</button>
            </td>
          </tr>
        </tbody>
      </table>
    </div>
    </div>
  </div>
</template>

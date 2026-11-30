<script setup lang="ts">
import type { Session, Subject, Tutor } from "~/types/student";

definePageMeta({ layout: "student", middleware: "auth" });

const api = useApi();
const auth = useAuthStore();

//DATOS DEL API
const {
  data: tutors, status: tutorsStatus, error: tutorsError, refresh: refreshTutors,
} = await useAsyncData("student-tutors", () => api<{ data: Tutor[] }>("/api/tutors"), {
  transform: (r) => r.data,
  default: () => [] as Tutor[],
});

const { data: subjects } = await useAsyncData("student-subjects", () => api<{ data: Subject[] }>("/api/subjects"), {
  transform: (r) => r.data,
  default: () => [] as Subject[],
});

const {
  data: sessions, status: sessionsStatus, error: sessionsError, refresh: refreshSessions,
} = await useAsyncData("student-sessions", () => api<{ data: Session[] }>("/api/bookings/mine"), {
  transform: (r) => r.data,
  default: () => [] as Session[],
});

const refreshAll = () => Promise.all([refreshSessions(), refreshTutors()]);

/*RESERVAR: BUSCADOR */
const search = ref("");
const PAGE_SIZE = 9;
const visibleCount = ref(PAGE_SIZE);

// Quita acentos y mayúsculas: "Cálculo" y "calculo" se tratan igual
const normalize = (s: string) =>
  s.normalize("NFD").replace(/\p{Diacritic}/gu, "").toLowerCase().trim();

const filteredTutors = computed(() => {
  const q = normalize(search.value);
  if (!q) return tutors.value;
  return tutors.value.filter(
    (t) =>
      t.subjects.some((s) => normalize(s.name).includes(q)) ||
      normalize(t.full_name).includes(q) ||
      normalize(t.career_name).includes(q)
  );
});

const visibleTutors = computed(() => filteredTutors.value.slice(0, visibleCount.value));

// Al cambiar la búsqueda, se vuelve a la primera página
watch(search, () => {
  visibleCount.value = PAGE_SIZE;
});

const bookingTutor = ref<Tutor | null>(null);

async function onBooked() {
  bookingTutor.value = null;
  await refreshAll();
}

// Historial: filtros
type Filter = "ALL" | "UPCOMING" | "COMPLETED";
const filter = ref<Filter>("ALL");

const filters: { value: Filter; label: string }[] = [
  { value: "ALL", label: "Todas" },
  { value: "UPCOMING", label: "Confirmadas" },
  { value: "COMPLETED", label: "Completadas" },
];

const count = (f: Filter) =>
  f === "ALL" ? sessions.value.length : sessions.value.filter((s) => sessionState(s) === f).length;

const filteredSessions = computed(() =>
  sessions.value
    .filter((s) => filter.value === "ALL" || sessionState(s) === filter.value)
    .sort((a, b) => new Date(b.starts_at).getTime() - new Date(a.starts_at).getTime())
);

const pendingProposals = computed(() => sessions.value.filter(hasProposal).length);

//Acciones sobre una sesión 
const actionError = ref("");
const busy = ref(false);

// Ejecuta una acción, muestra el error si falla y siempre vuelve a cargar los datos
async function act(fn: () => Promise<unknown>) {
  if (busy.value) return;
  busy.value = true;
  actionError.value = "";
  try {
    await fn();
  } catch (e) {
    actionError.value = apiError(e);
  } finally {
    await refreshAll();
    busy.value = false;
  }
}

function cancelSession(s: Session) {
  if (!canCancel(s)) return;
  if (!confirm(`¿Cancelar tu asesoría de ${subjectLabel(s)}?`)) return;
  act(() => api(`/api/bookings/${s.id}/cancel`, { method: "PATCH" }));
}

function acceptProposal(s: Session) {
  act(() => api(`/api/bookings/proposals/${s.proposal_id}/accept`, { method: "POST" }));
}

function rejectProposal(s: Session) {
  act(() => api(`/api/bookings/proposals/${s.proposal_id}/reject`, { method: "POST" }));
}

const detailsTarget = ref<Session | null>(null);
const rateTarget = ref<Session | null>(null);
const rateValue = ref<number | null>(null);

function openRate(s: Session) {
  rateTarget.value = s;
  rateValue.value = null;
}

function saveRating() {
  const s = rateTarget.value;
  const rating = rateValue.value;
  if (!s || !rating) return;
  rateTarget.value = null;
  act(() => api(`/api/bookings/${s.id}/review`, { method: "POST", body: { rating } }));
}
</script>

<template>
  
  <div class="mx-auto max-w-6xl space-y-12">
    <h1 class="mb-6 text-2xl font-bold">Hola, {{ auth.user?.full_name }} 👋</h1>
    <!-- Reservar nueva asesoría -->
    <section>
      <h3 class="text-2xl font-bold">Reservar nueva asesoría</h3>
      <p class="mt-1 text-sm text-muted">Encuentra al tutor ideal y elige el horario que te convenga.</p>

      <label class="mt-4 block max-w-md">
        <span class="mb-1 block text-sm font-medium text-slate-700">Buscar asesoría</span>
        <input
          v-model="search"
          type="search"
          placeholder="Materia, tutor o carrera..."
          class="w-full rounded-lg border border-slate-200 bg-white px-4 py-3 outline-none focus:border-brand-500 focus:ring-4 focus:ring-brand-100 [&::-webkit-calendar-picker-indicator]:hidden"
        />
      </label>

      <p v-if="tutorsError" class="mt-6 rounded-2xl bg-red-50 p-6 text-sm text-red-700 ring-1 ring-red-200">
        No se pudieron cargar los tutores.
        <button type="button" class="font-semibold underline" @click="refreshTutors()">Reintentar</button>
      </p>
      <p v-else-if="tutorsStatus === 'pending' && !tutors.length" class="mt-6 text-muted">Cargando tutores...</p>
      <template v-else-if="filteredTutors.length">
        <p class="mt-4 text-sm text-muted">
          Mostrando {{ visibleTutors.length }} de {{ filteredTutors.length }} tutores
        </p>
        <div class="mt-3 grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
          <TutorCard v-for="t in visibleTutors" :key="t.id" :tutor="t" @reserve="bookingTutor = $event" />
        </div>
        <div v-if="filteredTutors.length > visibleCount" class="mt-6 text-center">
          <button
            type="button"
            class="rounded-lg px-5 py-2.5 font-semibold text-brand-700 ring-1 ring-brand-200 hover:bg-brand-50"
            @click="visibleCount += PAGE_SIZE"
          >
            Mostrar más
          </button>
        </div>
      </template>
      <p v-else class="mt-6 rounded-2xl bg-white p-8 text-center text-muted ring-1 ring-slate-200">
        <template v-if="search">
          Ningún resultado para "{{ search }}".
          <button type="button" class="font-semibold text-brand-600 underline" @click="search = ''">Limpiar búsqueda</button>
        </template>
        <template v-else>Aún no hay tutores disponibles.</template>
      </p>
    </section>

    <!-- Historial y próximas reservaciones -->
    <section>
      <div class="flex flex-wrap items-end justify-between gap-3">
        <div>
          <h2 class="text-2xl font-bold">Historial y próximas reservaciones</h2>
          <p class="mt-1 text-sm text-muted">Gestiona tus asesorías y califica a tus tutores.</p>
        </div>
        <div class="flex gap-1 rounded-xl bg-slate-100 p-1">
          <button
            v-for="f in filters"
            :key="f.value"
            type="button"
            class="rounded-lg px-3 py-1.5 text-sm font-medium transition"
            :class="filter === f.value ? 'bg-white text-brand-700 shadow-sm' : 'text-muted'"
            @click="filter = f.value"
          >
            {{ f.label }} ({{ count(f.value) }})
          </button>
        </div>
      </div>

      <p v-if="pendingProposals" class="mt-4 rounded-xl bg-amber-50 px-4 py-3 text-sm font-medium text-amber-800 ring-1 ring-amber-200">
        Tienes {{ pendingProposals }} propuesta{{ pendingProposals === 1 ? "" : "s" }} de cambio de horario por responder.
      </p>
      <p v-if="actionError" class="mt-4 rounded-xl bg-red-50 px-4 py-3 text-sm text-red-700 ring-1 ring-red-200">
        {{ actionError }}
      </p>

      <p v-if="sessionsError" class="mt-6 rounded-2xl bg-red-50 p-6 text-sm text-red-700 ring-1 ring-red-200">
        No se pudo cargar tu historial.
        <button type="button" class="font-semibold underline" @click="refreshSessions()">Reintentar</button>
      </p>
      <p v-else-if="sessionsStatus === 'pending' && !sessions.length" class="mt-6 text-muted">Cargando sesiones...</p>
      <div v-else-if="filteredSessions.length" class="mt-6 space-y-3">
        <SessionCard
          v-for="s in filteredSessions"
          :key="s.id"
          :session="s"
          :busy="busy"
          @details="detailsTarget = $event"
          @cancel="cancelSession"
          @rate="openRate"
          @accept="acceptProposal"
          @reject="rejectProposal"
        />
      </div>
      <p v-else class="mt-6 rounded-2xl bg-white p-8 text-center text-muted ring-1 ring-slate-200">
        {{ filter === "ALL" ? "Aún no tienes asesorías." : "No hay sesiones en esta categoría." }}
      </p>
    </section>

    <!-- Modal: reservar -->
    <BookingModal v-if="bookingTutor" :tutor="bookingTutor" @close="bookingTutor = null" @booked="onBooked" />

    <!-- Modal: detalles -->
    <ModalBox v-if="detailsTarget" title="Detalles de la asesoría" @close="detailsTarget = null">
      <dl class="space-y-3 text-sm">
        <div><dt class="text-muted">Tutor</dt><dd class="font-medium">{{ detailsTarget.tutor_name }}</dd></div>
        <div><dt class="text-muted">Materia</dt><dd class="font-medium">{{ subjectLabel(detailsTarget) }}</dd></div>
        <div>
          <dt class="text-muted">Fecha y hora</dt>
          <dd class="font-medium">{{ formatRange(detailsTarget.starts_at, detailsTarget.ends_at) }}</dd>
        </div>
        <div>
          <dt class="text-muted">Estado</dt>
          <dd><StatusBadge :state="sessionState(detailsTarget)" /></dd>
        </div>
        <div v-if="detailsTarget.status === 'CANCELLED'">
          <dt class="text-muted">Cancelada por</dt>
          <dd class="font-medium">{{ detailsTarget.cancelled_by === "TUTOR" ? "El tutor" : "Ti" }}</dd>
          <dd v-if="detailsTarget.cancel_reason" class="mt-1 text-slate-700">Motivo: {{ detailsTarget.cancel_reason }}</dd>
        </div>
        <div v-if="detailsTarget.rating !== null">
          <dt class="text-muted">Tu calificación</dt>
          <dd><StarRating :model-value="detailsTarget.rating" readonly small /></dd>
        </div>
      </dl>
    </ModalBox>

    <!-- Modal: calificar -->
    <ModalBox v-if="rateTarget" title="Calificar tutor" @close="rateTarget = null">
      <p class="text-sm text-muted">
        ¿Cómo fue tu asesoría de <strong>{{ subjectLabel(rateTarget) }}</strong> con {{ rateTarget.tutor_name }}?
      </p>
      <div class="my-4 flex justify-center"><StarRating v-model="rateValue" /></div>
      <div class="flex justify-end gap-2">
        <button type="button" class="rounded-lg border border-slate-200 px-4 py-2" @click="rateTarget = null">
          Cancelar
        </button>
        <button
          type="button"
          class="rounded-lg bg-brand-600 px-4 py-2 font-semibold text-white hover:bg-brand-700 disabled:opacity-50"
          :disabled="!rateValue"
          @click="saveRating"
        >
          Guardar calificación
        </button>
      </div>
    </ModalBox>
  </div>
</template>
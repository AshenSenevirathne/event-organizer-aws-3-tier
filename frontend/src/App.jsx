import { useEffect, useRef, useState } from "react";

// Tailwind classes that are used more than once.
const inputClass =
  "mt-1 w-full rounded-lg border border-slate-400 px-3 py-2 font-normal";
const primaryButton =
  "cursor-pointer rounded-lg bg-teal-700 px-4 py-2 font-medium text-white hover:bg-teal-800 disabled:opacity-60";

// Call the API. The address has no domain, so the request goes to the server that
// sent this page: nginx, which passes it on to the backend.
async function request(options) {
  const res = await fetch("/api/events", options);
  const data = await res.json().catch(() => null);
  // Show the API's own error message if there is one.
  if (!res.ok || !data)
    throw new Error(data?.error || "Could not reach the server");
  return data;
}

export default function App() {
  // modal: the create form, events: the list, status: the message above the list,
  // formError: the message in the form, saving: true while an event is being saved.
  const modal = useRef(null);
  const [events, setEvents] = useState([]);
  const [status, setStatus] = useState("Loading…");
  const [formError, setFormError] = useState("");
  const [saving, setSaving] = useState(false);

  async function loadEvents() {
    try {
      const data = await request();
      setEvents(data);
      setStatus(data.length ? "" : "No events yet. Create the first one.");
    } catch (err) {
      setStatus(err.message);
    }
  }

  // Load the events once, when the page opens.
  useEffect(() => {
    loadEvents();
  }, []);

  async function handleSubmit(e) {
    // Stop the browser from reloading the page.
    e.preventDefault();
    const form = e.currentTarget;
    // Collect the fields by their "name": title, event_date, location, description.
    const values = Object.fromEntries(new FormData(form));
    setSaving(true);
    setFormError("");
    try {
      await request({
        method: "POST",
        headers: { "Content-Type": "application/json" },
        // Send UTC so the date does not depend on the server's timezone.
        body: JSON.stringify({
          ...values,
          event_date: new Date(values.event_date).toISOString(),
        }),
      });
      // Saved: empty the form, close it and show the new event.
      form.reset();
      modal.current.close();
      await loadEvents();
    } catch (err) {
      // Not saved: keep the form open, so nothing the user typed is lost.
      setFormError(err.message);
    } finally {
      setSaving(false);
    }
  }

  return (
    <main className="mx-auto max-w-4xl px-5 py-12">
      <header className="mb-8 flex flex-wrap items-center justify-between gap-4">
        <h1 className="text-4xl font-bold tracking-tight">Event Organizer</h1>
        <button
          className={primaryButton}
          onClick={() => modal.current.showModal()}
        >
          Create event
        </button>
      </header>

      {/* Loading, empty and error messages */}
      {status && (
        <p role="status" className="text-slate-600">
          {status}
        </p>
      )}

      {/* One card per event */}
      <ul className="grid gap-4 sm:grid-cols-2">
        {events.map((event) => (
          <li
            key={event.id}
            className="min-w-0 rounded-xl border border-slate-200 bg-white p-5 wrap-anywhere"
          >
            <p className="text-sm font-medium text-teal-700">
              {new Date(event.event_date).toLocaleString([], {
                dateStyle: "medium",
                timeStyle: "short",
              })}
            </p>
            <h2 className="mt-1 text-lg font-semibold">{event.title}</h2>
            <p className="text-slate-600">{event.location}</p>
            {event.description && (
              <p className="mt-3 whitespace-pre-wrap">{event.description}</p>
            )}
          </li>
        ))}
      </ul>

      {/* The create form. <dialog> is the browser's own modal: Esc closes it. */}
      <dialog
        ref={modal}
        aria-labelledby="modal-title"
        className="m-auto w-[calc(100%-2rem)] max-w-md rounded-2xl p-6 text-slate-900 shadow-xl backdrop:bg-slate-900/50"
      >
        <form onSubmit={handleSubmit} className="grid gap-4 font-medium">
          <h2 id="modal-title" className="text-xl font-semibold">
            Create event
          </h2>
          <label>
            Title
            <input
              className={inputClass}
              name="title"
              maxLength={255}
              required
            />
          </label>
          <label>
            Date and time
            <input
              className={inputClass}
              name="event_date"
              type="datetime-local"
              max="9999-12-31T23:59"
              required
            />
          </label>
          <label>
            Location
            <input
              className={inputClass}
              name="location"
              maxLength={255}
              required
            />
          </label>
          <label>
            Description (optional)
            <textarea className={inputClass} name="description" rows={3} />
          </label>
          {formError && (
            <p role="alert" className="text-red-700">
              {formError}
            </p>
          )}
          <div className="flex justify-end gap-2">
            <button
              type="button"
              className="cursor-pointer rounded-lg px-4 py-2 hover:bg-slate-100"
              onClick={() => modal.current.close()}
            >
              Cancel
            </button>
            <button className={primaryButton} disabled={saving}>
              {saving ? "Creating…" : "Create event"}
            </button>
          </div>
        </form>
      </dialog>
    </main>
  );
}

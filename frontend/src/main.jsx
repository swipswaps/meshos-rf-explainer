/*
 * Citations:
 *   https://developer.mozilla.org/en-US/docs/Web/Security/Defenses/Mixed_content
 *   https://developer.mozilla.org/en-US/docs/Web/Security/Defenses/Secure_Contexts
 *   https://developer.mozilla.org/en-US/docs/Web/HTTP/Guides/CORS/Errors
 *   ISBN 978-0132126953
 */
import React from "react";
import ReactDOM from "react-dom/client";
import WaterfallViz from "./WaterfallViz.jsx";

class RenderErrorBoundary extends React.Component {
  constructor(props) {
    super(props);
    this.state = { error: null };
  }
  static getDerivedStateFromError(error) {
    return { error };
  }
  render() {
    if (this.state.error) {
      return (
        <main style={{ fontFamily: "monospace", padding: 24 }}>
          <h1>Explainer Recovery Mode</h1>
          <p>{String(this.state.error)}</p>
        </main>
      );
    }
    return this.props.children;
  }
}

function App() {
  const [backendUrl, setBackendUrl] = React.useState(
    () => localStorage.getItem("mesh_backend_url") || "http://127.0.0.1:8000"
  );
  const [status, setStatus] = React.useState("probing");
  const [query, setQuery] = React.useState("");
  const [searchResults, setSearchResults] = React.useState([]);
  const [checkpoints, setCheckpoints] = React.useState(() => {
    try {
      return JSON.parse(localStorage.getItem("mesh_checkpoints") || "[]");
    } catch (_err) {
      return [];
    }
  });

  const isMixedContentRisk =
    window.location.protocol === "https:" && /^http:\/\/(127\.0\.0\.1|localhost)/i.test(backendUrl);

  React.useEffect(() => {
    let active = true;
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), 2500);
    fetch(`${backendUrl.replace(/\/+$/, "")}/api/health`, { signal: controller.signal })
      .then((r) => (r.ok ? r.json() : Promise.reject(new Error(`HTTP ${r.status}`))))
      .then((data) => {
        if (active) {
          setStatus(`docker-connected (${data.journal_mode}, ${data.vector_mode}, notes=${data.notes_count})`);
        }
      })
      .catch((err) => {
        if (active) {
          setStatus(
            `static-fallback (${err.name || "unreachable"}; mixed-content-risk=${String(isMixedContentRisk)})`
          );
        }
      })
      .finally(() => clearTimeout(timer));
    return () => {
      active = false;
      clearTimeout(timer);
      controller.abort();
    };
  }, [backendUrl, isMixedContentRisk]);

  const addCheckpoint = async () => {
    const entry = {
      id: Date.now(),
      protocol: "meshcore-meshtastic-reticulum",
      note: "ESP32-P4 multi-protocol + 2.4GHz SDR background contention checkpoint"
    };
    const next = [entry, ...checkpoints];
    setCheckpoints(next);
    localStorage.setItem("mesh_checkpoints", JSON.stringify(next));
    try {
      await fetch(`${backendUrl.replace(/\/+$/, "")}/api/notes`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({
          title: `Checkpoint ${entry.id}`,
          body: entry.note,
          protocol: entry.protocol,
          vector: [0.1, 0.8, 0.3]
        })
      });
    } catch (_err) {
      // Offline mode retains checkpoint in localStorage.
    }
  };

  const runSearch = async () => {
    try {
      const res = await fetch(
        `${backendUrl.replace(/\/+$/, "")}/api/search?q=${encodeURIComponent(query)}`
      );
      if (res.ok) {
        const data = await res.json();
        setSearchResults(data.results || []);
      }
    } catch (_err) {
      setSearchResults([]);
    }
  };

  const exportJson = () => {
    const blob = new Blob([JSON.stringify(checkpoints, null, 2)], { type: "application/json" });
    const url = URL.createObjectURL(blob);
    const a = document.createElement("a");
    a.href = url;
    a.download = "mesh_checkpoints.json";
    document.body.appendChild(a);
    a.click();
    a.remove();
    URL.revokeObjectURL(url);
  };

  return (
    <main style={{ fontFamily: "system-ui, sans-serif", maxWidth: 920, margin: "2rem auto", padding: "0 1rem" }}>
      <h1>MeshOS Multi-Protocol RF Audit Explainer</h1>
      <p><strong>Backend Plane:</strong> {status}</p>
      {isMixedContentRisk && (
        <p>
          HTTPS origin probing HTTP loopback may be blocked by Mixed Content or CORS policy; run local Vite or
          reverse-proxy TLS.
        </p>
      )}
      <label style={{ display: "block", marginBottom: 12 }}>
        Backend Endpoint:{" "}
        <input
          value={backendUrl}
          onChange={(e) => {
            setBackendUrl(e.target.value);
            localStorage.setItem("mesh_backend_url", e.target.value);
          }}
        />
      </label>
      <div style={{ display: "flex", gap: 8, marginBottom: 16 }}>
        <button type="button" onClick={addCheckpoint}>Save Local + Backend Checkpoint</button>
        <button type="button" onClick={exportJson}>Export Checkpoints JSON</button>
      </div>
      <WaterfallViz />
      <section style={{ marginTop: 16 }}>
        <h2>FTS5 Backend Query</h2>
        <input value={query} onChange={(e) => setQuery(e.target.value)} placeholder="meshtastic, SDR, E22" />
        <button type="button" onClick={runSearch}>Search</button>
        <ul>
          {searchResults.map((r) => (
            <li key={r.id}>{r.title}: {r.body}</li>
          ))}
        </ul>
      </section>
      <section style={{ marginTop: 16 }}>
        <h2>Persisted Checkpoints</h2>
        <ul>
          {checkpoints.map((c) => <li key={c.id}>{c.note}</li>)}
        </ul>
      </section>
    </main>
  );
}

const rootEl = document.getElementById("root");
if (rootEl) {
  ReactDOM.createRoot(rootEl).render(
    <React.StrictMode>
      <RenderErrorBoundary>
        <App />
      </RenderErrorBoundary>
    </React.StrictMode>
  );
}

import React, { useEffect, useMemo, useState } from "react";
import { ClipboardEdit, LayoutDashboard, Table2, Terminal } from "lucide-react";

const API_BASE = "http://localhost:5000/api";
const NAV_ITEMS = ["dashboard", "sql-runner", "data-entry", "tables"];
const RANK_OPTIONS = ["Bronze", "Silver", "Gold", "Platinum", "Diamond"];
const NAV_META = {
  dashboard: { icon: LayoutDashboard, label: "Dashboard" },
  "sql-runner": { icon: Terminal, label: "SQL Runner" },
  "data-entry": { icon: ClipboardEdit, label: "Data Entry" },
  tables: { icon: Table2, label: "Tables" },
};

const initialForm = {
  playerMode: "new",
  matchMode: "new",
  player: {
    player_id: "",
    player_name: "",
    rank_tier: "",
    level: "",
    account_created_date: "",
    status: "Legit",
  },
  match: {
    match_id: "",
    match_type: "",
    date_played: "",
  },
  behaviour: {
    kills: "",
    headshots: "",
    speed: "",
    reaction_time: "",
    ping: "",
    accuracy: "",
  },
};

function App() {
  const [activeView, setActiveView] = useState("dashboard");
  const [tables, setTables] = useState({});
  const [referenceData, setReferenceData] = useState({
    players: [],
    matches: [],
    match_types: [],
  });
  const [scripts, setScripts] = useState([]);
  const [scriptLogs, setScriptLogs] = useState([]);
  const [form, setForm] = useState(initialForm);
  const [loading, setLoading] = useState(false);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const [runningScript, setRunningScript] = useState("");
  const [deleteBy, setDeleteBy] = useState("player_id");
  const [deleteValue, setDeleteValue] = useState("");

  const tableNames = useMemo(() => Object.keys(tables), [tables]);
  const tableStats = useMemo(
    () =>
      tableNames.map((name) => ({
        name,
        rows: (tables[name] || []).length,
      })),
    [tableNames, tables]
  );

  const fetchAll = async () => {
    setLoading(true);
    setError("");
    try {
      const [tablesResponse, refResponse, scriptsResponse] = await Promise.all([
        fetch(`${API_BASE}/tables`),
        fetch(`${API_BASE}/reference-data`),
        fetch(`${API_BASE}/scripts`),
      ]);

      const tablesJson = await tablesResponse.json();
      const refJson = await refResponse.json();
      const scriptsJson = await scriptsResponse.json();

      if (!tablesResponse.ok) throw new Error(tablesJson.error || "Failed to fetch tables");
      if (!refResponse.ok) throw new Error(refJson.error || "Failed to fetch reference data");
      if (!scriptsResponse.ok) throw new Error(scriptsJson.error || "Failed to fetch SQL scripts");

      setTables(tablesJson);
      setReferenceData(refJson);
      setScripts(scriptsJson.scripts || []);
    } catch (apiError) {
      setError(apiError.message);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    fetchAll();
  }, []);

  const handleRootChange = (key, value) => {
    setForm((current) => ({ ...current, [key]: value }));
  };

  const handleNestedChange = (section, key, value) => {
    setForm((current) => ({
      ...current,
      [section]: { ...current[section], [key]: value },
    }));
  };

  const setupDb = async () => {
    setMessage("");
    setError("");
    setLoading(true);
    try {
      const response = await fetch(`${API_BASE}/setup`, { method: "POST" });
      const json = await response.json();
      if (!response.ok) throw new Error(json.error || "Setup failed");
      setMessage(json.message);
      setScriptLogs([
        {
          script: "schema.sql + seed.sql",
          status: "success",
          steps: (json.executions || []).flatMap((entry) => entry.steps || []),
          timestamp: new Date().toLocaleString(),
        },
      ]);
      await fetchAll();
    } catch (setupError) {
      setError(setupError.message);
    } finally {
      setLoading(false);
    }
  };

  const runScript = async (scriptName, options = {}) => {
    const { append = false } = options;
    setError("");
    setMessage("");
    setRunningScript(scriptName);
    try {
      const response = await fetch(`${API_BASE}/execute-script`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ script: scriptName }),
      });
      const json = await response.json();
      if (!response.ok) throw new Error(json.error || `Failed to execute ${scriptName}`);

      const entry = {
        ...json,
        timestamp: new Date().toLocaleString(),
      };
      if (append) {
        setScriptLogs((prev) => [...prev, entry]);
      } else {
        setScriptLogs([entry]);
      }
      setMessage(`${scriptName} executed successfully.`);
      await fetchAll();
    } catch (runError) {
      setError(runError.message);
    } finally {
      setRunningScript("");
    }
  };

  const runAllScripts = async () => {
    for (let i = 0; i < scripts.length; i += 1) {
      // First script replaces the output panel; later scripts append for this run only.
      // eslint-disable-next-line no-await-in-loop
      await runScript(scripts[i].file, { append: i > 0 });
    }
  };

  const submitFlow = async (event) => {
    event.preventDefault();
    setMessage("");
    setError("");
    setLoading(true);
    try {
      const response = await fetch(`${API_BASE}/player-flow`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(form),
      });
      const json = await response.json();
      if (!response.ok) throw new Error(json.error || "Insert failed");
      setMessage(
        `Flow inserted successfully. player_id=${json.player_id}, match_id=${json.match_id}`
      );
      setForm(initialForm);
      await fetchAll();
    } catch (submitError) {
      setError(submitError.message);
    } finally {
      setLoading(false);
    }
  };

  const deletePlayer = async (event) => {
    event.preventDefault();
    setMessage("");
    setError("");
    setLoading(true);
    try {
      let payload;
      if (deleteBy === "player_id") {
        const id = Number.parseInt(String(deleteValue).trim(), 10);
        if (Number.isNaN(id)) {
          throw new Error("Enter a valid numeric player ID.");
        }
        payload = { player_id: id };
      } else {
        payload = { player_name: String(deleteValue).trim() };
        if (!payload.player_name) {
          throw new Error("Enter a player name.");
        }
      }

      const response = await fetch(`${API_BASE}/delete-player`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });
      const json = await response.json();
      if (!response.ok) throw new Error(json.error || "Delete failed");
      setMessage(
        `Deleted ${json.deleted_count} player record(s): ${json.deleted_player_ids.join(", ")}`
      );
      setDeleteValue("");
      await fetchAll();
    } catch (deleteError) {
      setError(deleteError.message);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="page">
      <header className="header-card">
        <div className="header-text">
          <h1 className="title-gradient">Anti-Cheat SQL Dashboard</h1>
          <p className="subtitle-muted">Run scripts, inspect outputs, and manage player flow data from one UI.</p>
        </div>
        <div className="header-actions">
          <button
            onClick={setupDb}
            disabled={loading}
            className="btn btn-ghost"
          >
            Initialize DB
          </button>
          <button
            onClick={fetchAll}
            disabled={loading}
            className="btn btn-primary"
          >
            <span className={loading ? "refresh-dot pulsing" : "refresh-dot"} />
            Refresh
          </button>
        </div>
      </header>

      <nav className="nav-pill-bar">
        {NAV_ITEMS.map((item) => (
          <NavTab key={item} item={item} active={item === activeView} onClick={setActiveView} />
        ))}
      </nav>

      {message ? (
        <div className="notice notice-success">{message}</div>
      ) : null}
      {error ? (
        <div className="notice notice-error">{error}</div>
      ) : null}

      {activeView === "dashboard" && (
        <section className="stats-grid">
          {loading
            ? Array.from({ length: 6 }).map((_, idx) => (
                <article key={`skeleton-${idx}`} className="stat-card">
                  <div className="shimmer-block" />
                </article>
              ))
            : tableStats.map((stat) => (
                <article key={stat.name} className="stat-card">
                  <p className="stat-label">{stat.name}</p>
                  <p className="stat-value">{stat.rows}</p>
                  <p className="stat-sub">rows</p>
                </article>
              ))}
        </section>
      )}

      {activeView === "sql-runner" && (
        <>
          <section className="panel">
            <h2>Main SQL Scripts</h2>
            <p className="panel-subtitle">Execute your project scripts and inspect generated output tables only.</p>
            <div className="script-actions">
              <button
                onClick={runAllScripts}
                disabled={Boolean(runningScript)}
                className="btn btn-pill"
              >
                Run All Main Scripts
              </button>
              {scripts.map((script) => (
                <button
                  key={script.file}
                  onClick={() => runScript(script.file)}
                  disabled={Boolean(runningScript)}
                  className="btn btn-pill btn-script"
                >
                  {runningScript === script.file ? `Running ${script.file}...` : script.title}
                </button>
              ))}
            </div>
          </section>
          <section className="panel">
            <h2>Execution Output</h2>
            {scriptLogs.length === 0 ? (
              <p className="panel-subtitle">No script executed yet.</p>
            ) : (
              scriptLogs.map((log, index) => (
                <article key={`${log.script}-${index}`} className="log-card">
                  <h3 className="log-title">
                    {log.script} ({log.timestamp})
                  </h3>
                  {(log.steps || []).length === 0 ? (
                    <p className="panel-subtitle">No result table returned by this script.</p>
                  ) : (
                    (log.steps || []).map((step, stepIndex) => (
                      <div key={`${log.script}-step-${stepIndex}`} className="step-table-wrap">
                        <MiniTable columns={step.columns || []} rows={step.rows || []} />
                      </div>
                    ))
                  )}
                </article>
              ))
            )}
          </section>
        </>
      )}

      {activeView === "data-entry" && (
        <section className="panel">
          <h2>Insert Player Flow</h2>
          <form onSubmit={submitFlow} className="form-grid">
            <label className="field-label">
              Player Mode
              <select
                value={form.playerMode}
                onChange={(e) => handleRootChange("playerMode", e.target.value)}
                className="field-input"
              >
                <option value="new">New Player</option>
                <option value="existing">Existing Player</option>
              </select>
            </label>

            {form.playerMode === "existing" ? (
              <label className="field-label">
                Existing Player
                <select
                  required
                  value={form.player.player_id}
                  onChange={(e) => handleNestedChange("player", "player_id", e.target.value)}
                  className="field-input"
                >
                  <option value="">Select Player</option>
                  {referenceData.players.map((player) => (
                    <option key={player.player_id} value={player.player_id}>
                      {player.player_id} - {player.player_name}
                    </option>
                  ))}
                </select>
              </label>
            ) : (
              <>
                <label className="field-label">
                  Player Name
                  <input
                    required
                    value={form.player.player_name}
                    onChange={(e) => handleNestedChange("player", "player_name", e.target.value)}
                    className="field-input"
                  />
                </label>
                <label className="field-label">
                  Rank Tier
                  <select
                    value={form.player.rank_tier}
                    onChange={(e) => handleNestedChange("player", "rank_tier", e.target.value)}
                    className="field-input"
                  >
                    <option value="">Select Rank</option>
                    {RANK_OPTIONS.map((rank) => (
                      <option key={rank} value={rank}>
                        {rank}
                      </option>
                    ))}
                  </select>
                </label>
                <label className="field-label">
                  Level
                  <input
                    type="number"
                    value={form.player.level}
                    onChange={(e) => handleNestedChange("player", "level", e.target.value)}
                    className="field-input"
                  />
                </label>
                <label className="field-label">
                  Account Created Date
                  <input
                    type="date"
                    value={form.player.account_created_date}
                    onChange={(e) =>
                      handleNestedChange("player", "account_created_date", e.target.value)
                    }
                    className="field-input"
                  />
                </label>
              </>
            )}

            <label className="field-label">
              Match Mode
              <select
                value={form.matchMode}
                onChange={(e) => handleRootChange("matchMode", e.target.value)}
                className="field-input"
              >
                <option value="new">New Match</option>
                <option value="existing">Existing Match</option>
              </select>
            </label>

            {form.matchMode === "existing" ? (
              <label className="field-label">
                Existing Match
                <select
                  required
                  value={form.match.match_id}
                  onChange={(e) => handleNestedChange("match", "match_id", e.target.value)}
                  className="field-input"
                >
                  <option value="">Select Match</option>
                  {referenceData.matches.map((match) => (
                    <option key={match.match_id} value={match.match_id}>
                      {match.match_id} - {match.match_type}
                    </option>
                  ))}
                </select>
              </label>
            ) : (
              <>
                <label className="field-label">
                  Match Type
                  <select
                    required
                    value={form.match.match_type}
                    onChange={(e) => handleNestedChange("match", "match_type", e.target.value)}
                    className="field-input"
                  >
                    <option value="">Select Match Type</option>
                    {referenceData.match_types.map((matchType) => (
                      <option key={matchType} value={matchType}>
                        {matchType}
                      </option>
                    ))}
                  </select>
                </label>
                <label className="field-label">
                  Date Played
                  <input
                    type="date"
                    value={form.match.date_played}
                    onChange={(e) => handleNestedChange("match", "date_played", e.target.value)}
                    className="field-input"
                  />
                </label>
              </>
            )}

            <label className="field-label">
              Kills
              <input
                type="number"
                required
                value={form.behaviour.kills}
                onChange={(e) => handleNestedChange("behaviour", "kills", e.target.value)}
                className="field-input"
              />
            </label>
            <label className="field-label">
              Headshots
              <input
                type="number"
                required
                value={form.behaviour.headshots}
                onChange={(e) => handleNestedChange("behaviour", "headshots", e.target.value)}
                className="field-input"
              />
            </label>
            <label className="field-label">
              Speed
              <input
                type="number"
                step="0.01"
                required
                value={form.behaviour.speed}
                onChange={(e) => handleNestedChange("behaviour", "speed", e.target.value)}
                className="field-input"
              />
            </label>
            <label className="field-label">
              Reaction Time
              <input
                type="number"
                step="0.01"
                required
                value={form.behaviour.reaction_time}
                onChange={(e) => handleNestedChange("behaviour", "reaction_time", e.target.value)}
                className="field-input"
              />
            </label>
            <label className="field-label">
              Ping
              <input
                type="number"
                required
                value={form.behaviour.ping}
                onChange={(e) => handleNestedChange("behaviour", "ping", e.target.value)}
                className="field-input"
              />
            </label>
            <label className="field-label">
              Accuracy
              <input
                type="number"
                step="0.01"
                required
                value={form.behaviour.accuracy}
                onChange={(e) => handleNestedChange("behaviour", "accuracy", e.target.value)}
                className="field-input"
              />
            </label>

            <button
              type="submit"
              disabled={loading}
              className="btn btn-primary submit-full"
            >
              Submit Player Flow
            </button>
          </form>

          <div className="delete-panel">
            <h3>Delete Existing Player</h3>
            <p className="panel-subtitle">Delete by player ID or exact player name.</p>
            <form onSubmit={deletePlayer} className="delete-form">
              <label className="field-label">
                Delete By
                <select
                  value={deleteBy}
                  onChange={(e) => setDeleteBy(e.target.value)}
                  className="field-input"
                >
                  <option value="player_id">Player ID</option>
                  <option value="player_name">Player Name</option>
                </select>
              </label>
              <label className="field-label">
                {deleteBy === "player_id" ? "Player ID" : "Player Name"}
                <input
                  type={deleteBy === "player_id" ? "number" : "text"}
                  required
                  value={deleteValue}
                  onChange={(e) => setDeleteValue(e.target.value)}
                  className="field-input"
                  placeholder={deleteBy === "player_id" ? "Enter ID" : "Enter exact name"}
                />
              </label>
              <button type="submit" disabled={loading} className="btn btn-danger delete-btn">
                Delete Player
              </button>
            </form>
          </div>
        </section>
      )}

      {activeView === "tables" && (
        <section>
          <h2 className="section-title">All Core Tables</h2>
          {loading && <p className="panel-subtitle">Loading...</p>}
          {tableNames.map((tableName) => (
            <TableView key={tableName} name={tableName} rows={tables[tableName] || []} />
          ))}
        </section>
      )}
    </div>
  );
}

function TableView({ name, rows }) {
  if (rows.length === 0) {
    return (
      <article className="table-card">
        <h3>{name}</h3>
        <p className="panel-subtitle">No rows found.</p>
      </article>
    );
  }

  const columns = Object.keys(rows[0]);
  return (
    <article className="table-card">
      <h3>{name}</h3>
      <p className="panel-subtitle">{rows.length} rows</p>
      <div className="table-scroll">
        <table className="data-table">
          <thead>
            <tr>
              {columns.map((column) => (
                <th key={column}>{column}</th>
              ))}
            </tr>
          </thead>
          <tbody>
            {rows.map((row, index) => (
              <tr key={`${name}-${index}`}>
                {columns.map((column) => (
                  <td key={`${name}-${index}-${column}`}>{String(row[column] ?? "")}</td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </article>
  );
}

function MiniTable({ columns, rows }) {
  if (!Array.isArray(rows) || rows.length === 0) {
    return <p className="panel-subtitle">Returned 0 rows.</p>;
  }
  return (
    <div className="sql-table-scroll">
      <p className="sql-row-count">{rows.length} row(s)</p>
      <table className="sql-table">
        <thead>
          <tr>
            {columns.map((col, ci) => (
              <th key={`h-${ci}-${col || "_"}`}>{col}</th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((row, idx) => {
            const cells = Array.isArray(row) ? row : [row];
            return (
              <tr key={`${idx}-${columns.join("-")}`}>
                {cells.map((value, valueIdx) => (
                  <td key={`${idx}-${valueIdx}`}>{String(value ?? "")}</td>
                ))}
              </tr>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}

function NavTab({ item, active, onClick }) {
  const Icon = NAV_META[item].icon;
  return (
    <button
      onClick={() => onClick(item)}
      className={active ? "nav-tab active" : "nav-tab"}
    >
      <Icon size={16} className="nav-icon" />
      {NAV_META[item].label}
      <span className="tab-indicator" />
    </button>
  );
}

export default App;

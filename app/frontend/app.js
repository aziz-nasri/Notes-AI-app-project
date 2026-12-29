(() => {
  "use strict";

  const LIMITS = { title: 200, body: 10000, question: 500 };
  const STORAGE_KEY = "notes_auth_tokens";

  const state = {
    config: null, // { region, clientId }
    tokens: null, // { accessToken, refreshToken, email }
    challenge: null, // { session, username, challengeName }
    notes: [],
    selectedId: null, // null when creating a new note or nothing selected
    isCreatingNew: false,
    dirty: false,
    filter: "",
  };

  const $ = (id) => document.getElementById(id);

  // ---------- Views & Banners ----------
  function showView(view) {
    $("boot-view").hidden = view !== "boot";
    $("auth-view").hidden = view !== "auth";
    $("app-view").hidden = view !== "app";
  }

  function setBanner(elId, message, type = "error") {
    const el = $(elId);
    if (!message) {
      el.hidden = true;
      el.textContent = "";
      el.className = "banner";
      return;
    }
    el.textContent = message;
    el.className = `banner ${type}`;
    el.hidden = false;
  }

  function setAuthMode(mode) {
    setBanner("auth-banner", "");
    const showTabs = mode === "signin" || mode === "signup";
    $("auth-tabs").hidden = !showTabs;
    $("tab-signin").classList.toggle("active", mode === "signin");
    $("tab-signin").setAttribute("aria-selected", String(mode === "signin"));
    $("tab-signup").classList.toggle("active", mode === "signup");
    $("tab-signup").setAttribute("aria-selected", String(mode === "signup"));

    $("signin-form").hidden = mode !== "signin";
    $("signup-form").hidden = mode !== "signup";
    $("confirm-form").hidden = mode !== "confirm";
    $("new-password-form").hidden = mode !== "newPassword";
  }

  // ---------- Token Storage ----------
  function loadTokens() {
    try {
      const raw = sessionStorage.getItem(STORAGE_KEY);
      if (!raw) return null;
      const parsed = JSON.parse(raw);
      return parsed && parsed.accessToken ? parsed : null;
    } catch {
      return null;
    }
  }

  function saveTokens(tokens) {
    state.tokens = tokens;
    if (tokens) {
      sessionStorage.setItem(STORAGE_KEY, JSON.stringify(tokens));
    } else {
      sessionStorage.removeItem(STORAGE_KEY);
    }
  }

  // ---------- AWS Cognito JSON API (no external SDK needed) ----------
  async function cognitoCall(target, payload) {
    const endpoint = `https://cognito-idp.${state.config.region}.amazonaws.com/`;
    const response = await fetch(endpoint, {
      method: "POST",
      headers: {
        "Content-Type": "application/x-amz-json-1.1",
        "X-Amz-Target": `AWSCognitoIdentityProviderService.${target}`,
      },
      body: JSON.stringify(payload),
    });

    const data = await response.json().catch(() => ({}));
    if (!response.ok) {
      const error = new Error(data.message || data.Message || "Authentication failed.");
      error.code = (data.__type || "").split("#").pop();
      throw error;
    }
    return data;
  }

  async function signIn(email, password) {
    const result = await cognitoCall("InitiateAuth", {
      AuthFlow: "USER_PASSWORD_AUTH",
      ClientId: state.config.clientId,
      AuthParameters: { USERNAME: email, PASSWORD: password },
    });

    if (result.ChallengeName === "NEW_PASSWORD_REQUIRED") {
      state.challenge = {
        session: result.Session,
        username: email,
        challengeName: result.ChallengeName,
      };
      setAuthMode("newPassword");
      setBanner("auth-banner", "Please choose a new password to complete sign-in.", "info");
      return false;
    }

    if (!result.AuthenticationResult || !result.AuthenticationResult.AccessToken) {
      throw new Error("Sign-in did not return an access token.");
    }

    saveTokens({
      accessToken: result.AuthenticationResult.AccessToken,
      refreshToken: result.AuthenticationResult.RefreshToken || "",
      email,
    });
    return true;
  }

  async function completeNewPassword(newPassword) {
    const result = await cognitoCall("RespondToAuthChallenge", {
      ChallengeName: state.challenge.challengeName,
      ClientId: state.config.clientId,
      Session: state.challenge.session,
      ChallengeResponses: {
        USERNAME: state.challenge.username,
        NEW_PASSWORD: newPassword,
      },
    });

    if (!result.AuthenticationResult || !result.AuthenticationResult.AccessToken) {
      throw new Error("Password update did not return an access token.");
    }

    saveTokens({
      accessToken: result.AuthenticationResult.AccessToken,
      refreshToken: result.AuthenticationResult.RefreshToken || "",
      email: state.challenge.username,
    });
    state.challenge = null;
  }

  async function refreshSession() {
    if (!state.tokens || !state.tokens.refreshToken) return false;
    try {
      const result = await cognitoCall("InitiateAuth", {
        AuthFlow: "REFRESH_TOKEN_AUTH",
        ClientId: state.config.clientId,
        AuthParameters: { REFRESH_TOKEN: state.tokens.refreshToken },
      });
      if (!result.AuthenticationResult || !result.AuthenticationResult.AccessToken) {
        return false;
      }
      saveTokens({
        accessToken: result.AuthenticationResult.AccessToken,
        refreshToken: result.AuthenticationResult.RefreshToken || state.tokens.refreshToken,
        email: state.tokens.email,
      });
      return true;
    } catch {
      return false;
    }
  }

  async function signOut() {
    const token = state.tokens && state.tokens.accessToken;
    saveTokens(null);
    state.notes = [];
    state.selectedId = null;
    state.isCreatingNew = false;
    state.dirty = false;
    setBanner("app-banner", "");
    clearAiOutput();

    if (token && state.config) {
      try {
        await cognitoCall("GlobalSignOut", { AccessToken: token });
      } catch {
        // Local sign-out already cleared tokens.
      }
    }

    showView("auth");
    setAuthMode("signin");
  }

  // ---------- Backend API helper ----------
  async function apiFetch(path, options = {}, allowRefresh = true) {
    const headers = new Headers(options.headers || {});
    if (state.tokens && state.tokens.accessToken) {
      headers.set("Authorization", `Bearer ${state.tokens.accessToken}`);
    }
    if (options.body !== undefined) {
      headers.set("Content-Type", "application/json");
    }

    const response = await fetch(path, { ...options, headers });

    if (response.status === 401 && allowRefresh && state.tokens) {
      const refreshed = await refreshSession();
      if (refreshed) {
        return apiFetch(path, options, false);
      }
      await signOut();
      setBanner("auth-banner", "Your session expired. Please sign in again.", "info");
      throw new Error("Session expired.");
    }

    if (response.status === 204) return null;

    const data = await response.json().catch(() => null);
    if (!response.ok) {
      const message = (data && data.error) || `Request failed (${response.status})`;
      throw new Error(message);
    }
    return data;
  }

  // ---------- Notes State & Rendering ----------
  function formatDate(iso) {
    if (!iso) return "";
    const date = new Date(iso);
    if (Number.isNaN(date.getTime())) return "";
    return date.toLocaleString(undefined, {
      month: "short",
      day: "numeric",
      hour: "2-digit",
      minute: "2-digit",
    });
  }

  function getSelectedNote() {
    return state.notes.find((n) => n.id === state.selectedId) || null;
  }

  function updateCounters() {
    $("title-counter").textContent = `${$("note-title").value.length} / ${LIMITS.title}`;
    $("body-counter").textContent = `${$("note-body").value.length} / ${LIMITS.body}`;
    $("question-counter").textContent = `${$("ask-input").value.length} / ${LIMITS.question}`;
  }

  function setDirty(isDirty) {
    state.dirty = isDirty;
    const status = $("note-status");
    if (state.isCreatingNew) {
      status.textContent = "Unsaved new note";
      status.className = "status-text dirty";
    } else if (isDirty) {
      status.textContent = "Unsaved changes";
      status.className = "status-text dirty";
    } else {
      status.textContent = "Saved";
      status.className = "status-text saved";
    }
    $("unsaved-ai-hint").hidden = !(isDirty && !state.isCreatingNew);
  }

  function clearAiOutput() {
    $("ai-output").hidden = true;
    $("ai-output-text").textContent = "";
    $("ask-input").value = "";
    updateCounters();
  }

  function confirmDiscardIfDirty() {
    if (!state.dirty) return true;
    return window.confirm("You have unsaved changes. Discard them?");
  }

  function renderNotesList() {
    const list = $("notes-list");
    list.textContent = "";
    const needle = state.filter.trim().toLowerCase();

    const filtered = needle
      ? state.notes.filter(
          (n) =>
            n.title.toLowerCase().includes(needle) ||
            n.body.toLowerCase().includes(needle)
        )
      : state.notes;

    $("notes-empty").hidden = filtered.length > 0;
    if (filtered.length === 0) {
      $("notes-empty").textContent = needle
        ? "No notes match your filter."
        : "No notes yet. Create your first note.";
      return;
    }

    for (const note of filtered) {
      const btn = document.createElement("button");
      btn.type = "button";
      btn.className = "note-item";
      if (!state.isCreatingNew && note.id === state.selectedId) {
        btn.classList.add("active");
      }

      const title = document.createElement("span");
      title.className = "note-item-title";
      title.textContent = note.title || "Untitled";

      const preview = document.createElement("span");
      preview.className = "note-item-preview";
      preview.textContent = note.body ? note.body.replace(/\s+/g, " ").trim() : "Empty note";

      const date = document.createElement("span");
      date.className = "note-item-date";
      date.textContent = formatDate(note.updated_at);

      btn.append(title, preview, date);
      btn.addEventListener("click", () => selectNote(note.id));
      list.appendChild(btn);
    }
  }

  function renderEditor() {
    const hasSelection = state.isCreatingNew || state.selectedId !== null;
    $("empty-state").hidden = hasSelection;
    $("editor-panel").hidden = !hasSelection;

    if (!hasSelection) return;

    if (state.isCreatingNew) {
      $("note-title").value = "";
      $("note-body").value = "";
      $("note-updated").textContent = "";
      $("delete-note-btn").hidden = true;
      $("ai-panel").hidden = true;
      setDirty(false);
    } else {
      const note = getSelectedNote();
      if (!note) {
        state.selectedId = null;
        renderEditor();
        return;
      }
      $("note-title").value = note.title;
      $("note-body").value = note.body;
      $("note-updated").textContent = note.updated_at ? `Updated ${formatDate(note.updated_at)}` : "";
      $("delete-note-btn").hidden = false;
      $("ai-panel").hidden = false;
      setDirty(false);
    }

    clearAiOutput();
    updateCounters();
  }

  function selectNote(noteId) {
    if (!state.isCreatingNew && state.selectedId === noteId) return;
    if (!confirmDiscardIfDirty()) return;
    setBanner("app-banner", "");
    state.isCreatingNew = false;
    state.selectedId = noteId;
    renderNotesList();
    renderEditor();
  }

  function startNewNote() {
    if (!confirmDiscardIfDirty()) return;
    setBanner("app-banner", "");
    state.isCreatingNew = true;
    state.selectedId = null;
    renderNotesList();
    renderEditor();
    $("note-title").focus();
  }

  async function loadNotes() {
    const notes = await apiFetch("/api/notes");
    state.notes = Array.isArray(notes) ? notes : [];
    if (!state.isCreatingNew && state.notes.length > 0 && !getSelectedNote()) {
      state.selectedId = state.notes[0].id;
    }
    renderNotesList();
    renderEditor();
  }

  // ---------- Event Binding ----------
  function bindEvents() {
    $("tab-signin").addEventListener("click", () => setAuthMode("signin"));
    $("tab-signup").addEventListener("click", () => setAuthMode("signup"));
    $("back-to-signin-btn").addEventListener("click", () => setAuthMode("signin"));
    $("cancel-challenge-btn").addEventListener("click", () => {
      state.challenge = null;
      setAuthMode("signin");
    });

    $("signin-form").addEventListener("submit", async (e) => {
      e.preventDefault();
      const email = $("signin-email").value.trim();
      const password = $("signin-password").value;
      const btn = $("signin-submit");
      btn.disabled = true;
      setBanner("auth-banner", "");

      try {
        const signedIn = await signIn(email, password);
        if (signedIn) {
          $("signin-password").value = "";
          await enterApp();
        }
      } catch (err) {
        if (err.code === "UserNotConfirmedException") {
          $("confirm-email").value = email;
          setAuthMode("confirm");
          setBanner("auth-banner", "Please verify your email before signing in.", "info");
        } else {
          setBanner("auth-banner", err.message, "error");
        }
      } finally {
        btn.disabled = false;
      }
    });

    $("signup-form").addEventListener("submit", async (e) => {
      e.preventDefault();
      const email = $("signup-email").value.trim();
      const password = $("signup-password").value;
      const btn = $("signup-submit");
      btn.disabled = true;
      setBanner("auth-banner", "");

      try {
        await cognitoCall("SignUp", {
          ClientId: state.config.clientId,
          Username: email,
          Password: password,
          UserAttributes: [{ Name: "email", Value: email }],
        });
        $("signup-password").value = "";
        $("confirm-email").value = email;
        setAuthMode("confirm");
        setBanner("auth-banner", "Account created. Check your email for the verification code.", "success");
      } catch (err) {
        setBanner("auth-banner", err.message, "error");
      } finally {
        btn.disabled = false;
      }
    });

    $("confirm-form").addEventListener("submit", async (e) => {
      e.preventDefault();
      const email = $("confirm-email").value.trim();
      const code = $("confirm-code").value.trim();
      const btn = $("confirm-submit");
      btn.disabled = true;
      setBanner("auth-banner", "");

      try {
        await cognitoCall("ConfirmSignUp", {
          ClientId: state.config.clientId,
          Username: email,
          ConfirmationCode: code,
        });
        $("confirm-code").value = "";
        $("signin-email").value = email;
        setAuthMode("signin");
        setBanner("auth-banner", "Email verified. You can now sign in.", "success");
      } catch (err) {
        setBanner("auth-banner", err.message, "error");
      } finally {
        btn.disabled = false;
      }
    });

    $("resend-code-btn").addEventListener("click", async () => {
      const email = $("confirm-email").value.trim();
      if (!email) {
        setBanner("auth-banner", "Enter your email address first.", "error");
        return;
      }
      try {
        await cognitoCall("ResendConfirmationCode", {
          ClientId: state.config.clientId,
          Username: email,
        });
        setBanner("auth-banner", "Verification code resent.", "success");
      } catch (err) {
        setBanner("auth-banner", err.message, "error");
      }
    });

    $("new-password-form").addEventListener("submit", async (e) => {
      e.preventDefault();
      const newPassword = $("new-password-input").value;
      const btn = $("new-password-submit");
      btn.disabled = true;
      setBanner("auth-banner", "");

      try {
        await completeNewPassword(newPassword);
        $("new-password-input").value = "";
        await enterApp();
      } catch (err) {
        setBanner("auth-banner", err.message, "error");
      } finally {
        btn.disabled = false;
      }
    });

    $("signout-btn").addEventListener("click", async () => {
      if (!confirmDiscardIfDirty()) return;
      await signOut();
    });

    $("new-note-btn").addEventListener("click", startNewNote);
    $("empty-new-note-btn").addEventListener("click", startNewNote);

    $("search-input").addEventListener("input", (e) => {
      state.filter = e.target.value;
      renderNotesList();
    });

    $("note-title").addEventListener("input", () => {
      updateCounters();
      setDirty(true);
    });

    $("note-body").addEventListener("input", () => {
      updateCounters();
      setDirty(true);
    });

    $("ask-input").addEventListener("input", updateCounters);

    $("note-form").addEventListener("submit", async (e) => {
      e.preventDefault();
      const title = $("note-title").value;
      const body = $("note-body").value;

      if (!title.trim()) {
        setBanner("app-banner", "Title is required.", "error");
        return;
      }

      const btn = $("save-note-btn");
      btn.disabled = true;
      setBanner("app-banner", "");

      try {
        if (state.isCreatingNew) {
          const created = await apiFetch("/api/notes", {
            method: "POST",
            body: JSON.stringify({ title, body }),
          });
          state.notes.unshift(created);
          state.isCreatingNew = false;
          state.selectedId = created.id;
        } else {
          const updated = await apiFetch(`/api/notes/${state.selectedId}`, {
            method: "PUT",
            body: JSON.stringify({ title, body }),
          });
          state.notes = [
            updated,
            ...state.notes.filter((n) => n.id !== updated.id),
          ];
        }
        renderNotesList();
        renderEditor();
      } catch (err) {
        setBanner("app-banner", err.message, "error");
      } finally {
        btn.disabled = false;
      }
    });

    $("delete-note-btn").addEventListener("click", async () => {
      if (!state.selectedId) return;
      if (!window.confirm("Delete this note permanently?")) return;

      const btn = $("delete-note-btn");
      btn.disabled = true;
      setBanner("app-banner", "");

      try {
        const id = state.selectedId;
        await apiFetch(`/api/notes/${id}`, { method: "DELETE" });
        state.notes = state.notes.filter((n) => n.id !== id);
        state.selectedId = state.notes.length > 0 ? state.notes[0].id : null;
        state.dirty = false;
        renderNotesList();
        renderEditor();
      } catch (err) {
        setBanner("app-banner", err.message, "error");
      } finally {
        btn.disabled = false;
      }
    });

    $("summarize-btn").addEventListener("click", async () => {
      if (!state.selectedId) return;
      const btn = $("summarize-btn");
      const askBtn = $("ask-btn");
      btn.disabled = true;
      askBtn.disabled = true;
      setBanner("app-banner", "");

      try {
        const data = await apiFetch(`/api/notes/${state.selectedId}/summarize`, {
          method: "POST",
        });
        $("ai-output-label").textContent = "Summary";
        $("ai-output-text").textContent = data.answer || "";
        $("ai-output").hidden = false;
      } catch (err) {
        setBanner("app-banner", err.message, "error");
      } finally {
        btn.disabled = false;
        askBtn.disabled = false;
      }
    });

    $("ask-form").addEventListener("submit", async (e) => {
      e.preventDefault();
      if (!state.selectedId) return;
      const question = $("ask-input").value.trim();
      if (!question) return;

      const btn = $("ask-btn");
      const sumBtn = $("summarize-btn");
      btn.disabled = true;
      sumBtn.disabled = true;
      setBanner("app-banner", "");

      try {
        const data = await apiFetch(`/api/notes/${state.selectedId}/ask`, {
          method: "POST",
          body: JSON.stringify({ question }),
        });
        $("ai-output-label").textContent = "Answer";
        $("ai-output-text").textContent = data.answer || "";
        $("ai-output").hidden = false;
      } catch (err) {
        setBanner("app-banner", err.message, "error");
      } finally {
        btn.disabled = false;
        sumBtn.disabled = false;
      }
    });

    $("ai-clear-btn").addEventListener("click", clearAiOutput);

    window.addEventListener("beforeunload", (e) => {
      if (state.dirty) {
        e.preventDefault();
        e.returnValue = "";
      }
    });
  }

  // ---------- Startup ----------
  async function enterApp() {
    $("user-label").textContent = (state.tokens && state.tokens.email) || "";
    showView("app");
    setBanner("app-banner", "");
    try {
      await loadNotes();
    } catch (err) {
      setBanner("app-banner", err.message, "error");
    }
  }

  async function init() {
    bindEvents();
    try {
      const response = await fetch("/api/config");
      if (!response.ok) throw new Error("Failed to load app configuration.");
      state.config = await response.json();
    } catch (err) {
      showView("auth");
      setAuthMode("signin");
      setBanner("auth-banner", err.message, "error");
      return;
    }

    const stored = loadTokens();
    if (stored) {
      state.tokens = stored;
      await enterApp();
    } else {
      showView("auth");
      setAuthMode("signin");
    }
  }

  document.addEventListener("DOMContentLoaded", init);
})();
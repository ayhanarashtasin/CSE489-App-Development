// Public application form. Talks to Supabase with the publishable key only:
//   get_public_form -> submit_form_application -> Storage upload -> finalize_form_application
// then pings screen-application (fire and forget) so the AI screening starts.
// All user-supplied text is inserted with textContent, never innerHTML.

const CONFIG = window.APP_CONFIG || {};
const BASE = (CONFIG.supabaseUrl || "").replace(/\/$/, "");
const KEY = CONFIG.publishableKey || "";
const MAX_CV_BYTES = 10 * 1024 * 1024;
const SVG_NS = "http://www.w3.org/2000/svg";
const root = document.getElementById("app");

function el(tag, props = {}, ...children) {
  const node = document.createElement(tag);
  for (const [name, value] of Object.entries(props)) {
    if (value === undefined || value === null || value === false) continue;
    if (name === "text") node.textContent = value;
    else if (name === "class") node.className = value;
    else if (name.startsWith("on")) node.addEventListener(name.slice(2), value);
    else node.setAttribute(name, value === true ? "" : value);
  }
  for (const child of children.flat()) {
    if (child === null || child === undefined || child === false) continue;
    node.append(child.nodeType ? child : document.createTextNode(String(child)));
  }
  return node;
}

const ICONS = {
  briefcase: ["M8 7V5a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2", "M3 9a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2Z"],
  calendar: ["M8 2v4", "M16 2v4", "M3 10h18", "M5 4h14a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2Z"],
  upload: ["M12 16V4", "m7 9 5-5 5 5", "M4 20h16"],
  check: ["M20 6 9 17l-5-5"],
  arrow: ["M5 12h14", "m13 6 6 6-6 6"],
  lock: ["M7 11V7a5 5 0 0 1 10 0v4", "M5 11h14a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-7a2 2 0 0 1 2-2Z"],
  link: ["M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71", "M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"],
  spark: ["M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9L12 3Z"],
  quiz: ["M9 11l3 3L22 4", "M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11"],
  theme: ["M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z"],
  alert: ["M12 9v4", "M12 17h.01", "M10.29 3.86 1.82 18a2 2 0 0 0 1.71 3h16.94a2 2 0 0 0 1.71-3L13.71 3.86a2 2 0 0 0-3.42 0Z"],
};

function svgIcon(name, size = 18) {
  const svg = document.createElementNS(SVG_NS, "svg");
  svg.setAttribute("width", String(size));
  svg.setAttribute("height", String(size));
  svg.setAttribute("viewBox", "0 0 24 24");
  svg.setAttribute("fill", "none");
  svg.setAttribute("stroke", "currentColor");
  svg.setAttribute("stroke-width", "2");
  svg.setAttribute("stroke-linecap", "round");
  svg.setAttribute("stroke-linejoin", "round");
  svg.setAttribute("aria-hidden", "true");
  for (const d of ICONS[name] || []) {
    const path = document.createElementNS(SVG_NS, "path");
    path.setAttribute("d", d);
    svg.append(path);
  }
  return svg;
}

function initTheme() {
  try {
    const saved = localStorage.getItem("gradgate_theme");
    if (saved === "light" || saved === "dark") {
      document.documentElement.dataset.theme = saved;
    }
  } catch { /* ignore storage restrictions */ }
}

function toggleTheme() {
  const current = document.documentElement.dataset.theme;
  const prefersDark = window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches;
  const next = current === "dark" ? "light" : current === "light" ? "dark" : prefersDark ? "light" : "dark";
  document.documentElement.dataset.theme = next;
  try { localStorage.setItem("gradgate_theme", next); } catch { /* ignore */ }
}

function topbar(lightSurface = false) {
  return el("div", { class: "topbar" },
    el("span", { class: lightSurface ? "brand-pill brand-pill-light" : "brand-pill" },
      svgIcon("briefcase", 15),
      "GradGate"),
    el("button", {
      type: "button",
      class: lightSurface ? "theme-btn theme-btn-light" : "theme-btn",
      "aria-label": "Toggle color theme",
      title: "Switch light or dark theme",
      onclick: toggleTheme,
    }, svgIcon("theme", 18)));
}

function show(...nodes) {
  root.replaceChildren(el("section", { class: "shell" }, ...nodes));
  window.scrollTo({ top: 0 });
}

class ApiError extends Error {
  constructor(message, status) {
    super(message);
    this.status = status;
  }
}

async function api(path, init) {
  let response;
  try {
    response = await fetch(BASE + path, {
      ...init,
      headers: { apikey: KEY, ...(init && init.headers) },
    });
  } catch {
    throw new ApiError("Could not reach the server. Check your connection and try again.", 0);
  }
  if (!response.ok) {
    let message = "Something went wrong. Please try again.";
    try {
      const body = await response.json();
      if (body && typeof body.message === "string" && response.status < 500) message = body.message;
    } catch { /* keep generic message */ }
    throw new ApiError(message, response.status);
  }
  const type = response.headers.get("content-type") || "";
  return type.includes("json") ? response.json() : null;
}

const rpc = (name, body) =>
  api(`/rest/v1/rpc/${name}`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  });

function slugFromLocation() {
  const match = location.pathname.match(/^\/f\/([0-9a-f]{12})\/?$/i);
  if (match) return match[1].toLowerCase();
  const query = new URLSearchParams(location.search).get("f");
  return query && /^[0-9a-f]{12}$/i.test(query) ? query.toLowerCase() : null;
}

function onboardingRoot() {
  document.title = "Open your application link · GradGate";
  show(
    el("div", { class: "onboard-wrap" },
      topbar(true),
      el("div", { class: "onboard-hero rise" },
        el("span", { class: "glass-pill" }, svgIcon("link", 14), "Candidate Portal"),
        el("p", { class: "onboard-hero-title", text: "Apply in minutes. No account required." }),
        el("p", { class: "onboard-hero-sub", text: "Private PDF CV upload · Evidence-based review · Fair mobile exams" })),
      el("div", { class: "onboard-body" },
        el("div", { class: "step-bars", "aria-hidden": "true" },
          el("span", { class: "step-bar active" }),
          el("span", { class: "step-bar" }),
          el("span", { class: "step-bar" })),
        el("h1", { class: "display-h1 rise rise-1", text: "Open your application link" }),
        el("p", { class: "muted rise rise-1", text: "Use the link that the company shared with you to apply." }),
        el("div", { class: "panel rise rise-2" },
          el("div", { class: "step-row" },
            el("span", { class: "icon-badge" }, svgIcon("link", 19)),
            el("div", {},
              el("strong", { text: "1. Open the company's link" }),
              el("p", { text: "Fill in the role questions and attach your PDF CV directly in your browser." }))),
          el("div", { class: "step-row" },
            el("span", { class: "icon-badge" }, svgIcon("spark", 19)),
            el("div", {},
              el("strong", { text: "2. Structured CV review" }),
              el("p", { text: "AI helps compare CV evidence against job requirements; hiring teams make every decision." }))),
          el("div", { class: "step-row" },
            el("span", { class: "icon-badge" }, svgIcon("quiz", 19)),
            el("div", {},
              el("strong", { text: "3. Take your exam in GradGate" }),
              el("p", { text: "Shortlisted candidates receive an email with a temporary login for the Android app." })))),
        el("div", { class: "privacy-foot rise rise-3" },
          svgIcon("lock", 16),
          el("span", { text: "Your CV is stored privately and shared only with the hiring company." })))));
}

function message(title, body, iconName = "alert", toneClass = "warn") {
  document.title = `${title} · GradGate`;
  show(
    el("div", { class: "hero hero-compact" },
      topbar(false),
      el("h1", { class: "hero-title", text: title })),
    el("div", { class: "sheet" },
      el("div", { class: "card center rise" },
        el("div", { class: `empty-icon ${toneClass}` }, svgIcon(iconName, 30)),
        el("p", { class: "muted", text: body }))));
}

async function main() {
  initTheme();
  if (!BASE || !KEY) return message("Not configured", "This form is not connected to a server yet.");
  const slug = slugFromLocation();
  if (!slug) return onboardingRoot();
  let form;
  try {
    form = await rpc("get_public_form", { p_slug: slug });
  } catch (error) {
    if (error.status === 404) return message("Link not found", "This application link is not valid. Please check it with the company.");
    return message("Something went wrong", error.message);
  }
  document.title = `${form.title} · ${form.company}`;
  if (!form.accepting) {
    return show(
      heroHeader(form),
      el("div", { class: "sheet" },
        el("div", { class: "card center rise" },
          el("div", { class: "empty-icon warn" }, svgIcon("lock", 28)),
          el("h2", { text: "Applications are closed" }),
          el("p", { class: "muted", text: form.closed_reason || "This form is not accepting applications right now." }))));
  }
  renderForm(slug, form);
}

function heroHeader(form) {
  const deadline = new Date(form.deadline);
  return el("div", { class: "hero" },
    topbar(false),
    el("p", { class: "company-kicker", text: form.company }),
    el("h1", { class: "hero-title", text: form.title }),
    el("p", { class: "hero-role", text: form.job_title }),
    el("div", { class: "hero-chips" },
      el("span", { class: "glass-pill" },
        svgIcon("calendar", 14),
        `Apply by ${deadline.toLocaleDateString(undefined, { dateStyle: "medium" })}`)));
}

function roleDetailsCard(form) {
  const hasDetails = Boolean(form.intro || form.description || (form.requirements && form.requirements.length));
  if (!hasDetails) return null;
  return el("div", { class: "card rise" },
    form.intro ? el("p", { class: "intro-copy", text: form.intro }) : null,
    form.description
      ? el("details", {}, el("summary", { text: "About the role" }), el("p", { text: form.description }))
      : null,
    form.requirements && form.requirements.length
      ? el("details", {},
          el("summary", { text: "What we look for" }),
          el("ul", { class: "req" }, form.requirements.map((r) =>
            el("li", { text: `${r.label}${r.type === "required" ? "" : " (preferred)"}` }))))
      : null);
}

function renderForm(slug, form) {
  const controls = new Map(); // key -> {read(): any, focus(): void, setError(msg)}
  const nodes = [];

  const addField = (key, labelText, required, build, help) => {
    const id = `f_${key}`;
    const errorNode = el("p", { class: "error", id: `${id}_err`, role: "alert" });
    errorNode.hidden = true;
    const { input, read, focusTarget } = build(id, `${id}_err`);
    const labelNode = el("label", { for: id, id: `${id}_lbl`, text: required ? labelText : `${labelText} (optional)` });
    const wrapper = el("div", { class: "field" }, labelNode, input, help ? el("p", { class: "help", text: help }) : null, errorNode);
    nodes.push(wrapper);
    const ctl = {
      read,
      focus: () => (focusTarget || input).focus(),
      setError(text) {
        errorNode.textContent = text || "";
        errorNode.hidden = !text;
        const target = focusTarget || input;
        if (target.setAttribute) target.setAttribute("aria-invalid", text ? "true" : "false");
      },
    };
    for (const type of ["input", "change"]) input.addEventListener(type, () => ctl.setError(""));
    controls.set(key, ctl);
    return ctl;
  };

  const textInput = (type, extra = {}) => (id, errId) => {
    const input = el(type === "textarea" ? "textarea" : "input", {
      id, name: id, type: type === "textarea" ? undefined : type,
      "aria-describedby": errId, autocomplete: extra.autocomplete, inputmode: extra.inputmode,
      maxlength: extra.maxlength, step: extra.step, min: extra.min, max: extra.max,
      rows: type === "textarea" ? 4 : undefined,
    });
    return { input, read: () => input.value.trim() };
  };

  addField("fullName", "Full name", true, textInput("text", { autocomplete: "name", maxlength: 100 }));
  addField("email", "Email", true, textInput("email", { autocomplete: "email", maxlength: 254 }),
    "If you are shortlisted, your exam login is sent to this address.");
  addField("phone", "Phone", false, textInput("tel", { autocomplete: "tel", maxlength: 30 }));

  for (const field of form.fields) {
    const key = field.fieldId;
    const required = field.required === true;
    const label = field.label;
    if (field.kind === "select") {
      addField(key, label, required, (id, errId) => {
        const input = el("select", { id, name: id, "aria-describedby": errId },
          el("option", { value: "", text: "Select…" }),
          field.options.map((o) => el("option", { value: o, text: o })));
        return { input, read: () => input.value };
      }, field.help);
    } else if (field.kind === "yesNo") {
      addField(key, label, required, (id, errId) => {
        const group = el("div", { class: "radios", role: "radiogroup", id, "aria-describedby": errId, "aria-labelledby": `${id}_lbl` },
          ["Yes", "No"].map((answer) => el("label", {}, el("input", { type: "radio", name: id, value: answer }), answer)));
        return {
          input: group,
          read: () => { const c = group.querySelector("input:checked"); return c ? c.value === "Yes" : null; },
          focusTarget: group.querySelector("input"),
        };
      }, field.help);
    } else if (field.kind === "longText") {
      addField(key, label, required, textInput("textarea", { maxlength: 3000 }), field.help);
    } else if (field.kind === "number") {
      addField(key, label, required, textInput("number", { inputmode: "decimal", step: "any", min: field.min, max: field.max }),
        field.help || (field.min !== undefined && field.max !== undefined ? `Between ${field.min} and ${field.max}` : undefined));
    } else if (field.kind === "email") {
      addField(key, label, required, textInput("email", { maxlength: 300 }), field.help);
    } else if (field.kind === "url") {
      addField(key, label, required, textInput("url", { maxlength: 300, inputmode: "url" }), field.help || "Starts with https://");
    } else {
      addField(key, label, required, textInput("text", { maxlength: 300 }), field.help);
    }
  }

  // CV picker
  const fileInput = el("input", { type: "file", id: "f_cv", name: "cv", accept: "application/pdf,.pdf", "aria-describedby": "f_cv_err" });
  const fileTitle = el("strong", { text: "Choose your CV (PDF)" });
  const fileHint = el("span", { class: "muted", text: "PDF only, up to 10 MB" });
  const fileDrop = el("label", { class: "file", for: "f_cv" },
    fileInput,
    el("span", { class: "icon-badge" }, svgIcon("upload", 19)),
    fileTitle,
    fileHint);
  const cvError = el("p", { class: "error", id: "f_cv_err", role: "alert" });
  cvError.hidden = true;
  fileInput.addEventListener("change", () => {
    const file = fileInput.files[0];
    fileTitle.textContent = file ? file.name : "Choose your CV (PDF)";
    fileHint.textContent = file ? `${Math.ceil(file.size / 1024)} KB` : "PDF only, up to 10 MB";
    fileDrop.classList.toggle("has-file", Boolean(file));
    cvError.hidden = true;
  });
  nodes.push(el("div", { class: "field" }, el("label", { for: "f_cv", text: "CV" }), fileDrop, cvError));

  const consent = el("input", { type: "checkbox", id: "f_consent", "aria-describedby": "f_consent_err" });
  const consentError = el("p", { class: "error", id: "f_consent_err", role: "alert" });
  consentError.hidden = true;
  consent.addEventListener("change", () => { consentError.hidden = true; });
  nodes.push(el("div", { class: "field" },
    el("label", { class: "check", for: "f_consent" }, consent, el("span", { text: form.consent_text })),
    consentError));

  const banner = el("div", { class: "banner", role: "alert" });
  banner.hidden = true;
  const steps = el("ol", { class: "steps" },
    el("li", { text: "Sending your details" }),
    el("li", { text: "Uploading your CV" }),
    el("li", { text: "Finishing" }));
  steps.hidden = true;
  const submit = el("button", { class: "primary", type: "submit" },
    el("span", { text: "Send application" }),
    svgIcon("arrow", 18));
  const formNode = el("form", { novalidate: true },
    el("h2", { class: "section-label", text: "Your application" }),
    banner, ...nodes, submit, steps);

  const setStep = (index) => [...steps.children].forEach((li, i) => {
    li.className = i < index ? "done" : i === index ? "active" : "";
  });

  formNode.addEventListener("submit", async (event) => {
    event.preventDefault();
    banner.hidden = true;
    const errors = validate(form, controls, fileInput, consent, cvError, consentError);
    if (errors.length) {
      errors[0].focus();
      return;
    }
    submit.disabled = true;
    steps.hidden = false;
    try {
      setStep(0);
      const responses = {};
      for (const field of form.fields) {
        const value = controls.get(field.fieldId).read();
        if (value !== "" && value !== null) responses[field.fieldId] = field.kind === "number" ? Number(value) : value;
      }
      const started = await rpc("submit_form_application", {
        p_slug: slug,
        p_full_name: controls.get("fullName").read(),
        p_email: controls.get("email").read(),
        p_phone: controls.get("phone").read() || null,
        p_responses: responses,
        p_consent: true,
      });
      setStep(1);
      await api(`/storage/v1/object/cv-documents/${started.upload_path}`, {
        method: "POST",
        headers: { "Content-Type": "application/pdf", "x-upsert": "false" },
        body: fileInput.files[0],
      });
      setStep(2);
      await rpc("finalize_form_application", {
        p_application_id: started.application_id,
        p_upload_path: started.upload_path,
        p_file_name: fileInput.files[0].name,
      });
      await Promise.race([
        fetch(`${BASE}/functions/v1/screen-application`, {
          method: "POST",
          keepalive: true,
          headers: { apikey: KEY, "Content-Type": "application/json" },
          body: JSON.stringify({ application_id: started.application_id }),
        }).catch(() => null),
        new Promise((resolve) => setTimeout(resolve, 3000)),
      ]);
      success(form, controls.get("email").read());
    } catch (error) {
      banner.textContent = error.message;
      banner.hidden = false;
      banner.scrollIntoView({ block: "center" });
      submit.disabled = false;
      steps.hidden = true;
    }
  });

  show(
    heroHeader(form),
    el("div", { class: "sheet" },
      roleDetailsCard(form),
      el("div", { class: "card rise rise-1" }, formNode),
      el("div", { class: "privacy-foot rise rise-2" },
        svgIcon("lock", 16),
        el("span", { text: "CVs are stored privately and shared only with the hiring company. People make all hiring decisions." }))));
}

function validate(form, controls, fileInput, consent, cvError, consentError) {
  const failures = [];
  const fail = (ctl, text) => { ctl.setError(text); failures.push(ctl); };
  const check = (key, label, required, test) => {
    const ctl = controls.get(key);
    const value = ctl.read();
    ctl.setError("");
    if (value === "" || value === null) {
      if (required) fail(ctl, `Please answer "${label}".`);
      return;
    }
    const problem = test ? test(value) : null;
    if (problem) fail(ctl, problem);
  };
  check("fullName", "Full name", true, (v) => (v.length < 2 ? "Enter your full name." : null));
  check("email", "Email", true, (v) => (/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(v) ? null : "Enter a valid email address."));
  check("phone", "Phone", false, (v) => (/^[0-9+() -]{6,30}$/.test(v) ? null : "Enter a valid phone number."));
  for (const field of form.fields) {
    check(field.fieldId, field.label, field.required === true, (v) => {
      if (field.kind === "number") {
        const n = Number(v);
        if (!Number.isFinite(n)) return "Enter a number.";
        if ((field.min !== undefined && n < field.min) || (field.max !== undefined && n > field.max)) {
          return `Enter a value between ${field.min} and ${field.max}.`;
        }
      }
      if (field.kind === "email" && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(v)) return "Enter a valid email address.";
      if (field.kind === "url" && !/^https?:\/\/\S{3,300}$/.test(v)) return "Enter a link starting with http:// or https://";
      return null;
    });
  }
  const file = fileInput.files[0];
  cvError.hidden = true;
  if (!file) {
    cvError.textContent = "Attach your CV as a PDF.";
    cvError.hidden = false;
    failures.push({ focus: () => fileInput.focus() });
  } else if (file.size > MAX_CV_BYTES) {
    cvError.textContent = "Your CV must be 10 MB or smaller.";
    cvError.hidden = false;
    failures.push({ focus: () => fileInput.focus() });
  } else if (file.size < 100 || !/\.pdf$/i.test(file.name)) {
    cvError.textContent = "Choose a PDF file.";
    cvError.hidden = false;
    failures.push({ focus: () => fileInput.focus() });
  }
  consentError.hidden = true;
  if (!consent.checked) {
    consentError.textContent = "Agree to the data notice to apply.";
    consentError.hidden = false;
    failures.push({ focus: () => consent.focus() });
  }
  return failures;
}

function success(form, email) {
  document.title = "Application received · GradGate";
  show(
    el("div", { class: "hero hero-compact" },
      topbar(false),
      el("p", { class: "company-kicker", text: form.company }),
      el("h1", { class: "hero-title", text: "Application received" }),
      el("p", { class: "hero-role", text: form.job_title })),
    el("div", { class: "sheet" },
      el("div", { class: "card success center rise" },
        el("div", { class: "empty-icon ok" }, svgIcon("check", 32)),
        el("p", { text: `Thank you for applying to ${form.job_title} at ${form.company}.` }),
        el("p", { class: "muted", text: `The hiring team will review your CV. If you are shortlisted, you will receive an email at ${email} with your exam login.` }),
        el("p", { class: "muted", text: "You can close this page." }))));
}

main();

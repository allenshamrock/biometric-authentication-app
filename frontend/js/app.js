/**
 * Flow:
 * 1. Signup → Welcome (activate or skip) → Dashboard
 * 2. Dashboard → Activate Face Login (background scan, no video shown)
 * 3. Login → picker → Face OR Password
 * 4. Face login: background scan → success → dashboard | fail → back to picker
 */

let token         = localStorage.getItem("token");
let enrollStream  = null;
let loginStream   = null;

// ── Toast ──────────────────────────────────────────────────────

function showMessage(msg, type = "info") {
    const el = document.getElementById("message");
    el.textContent = msg;
    el.className = `message show ${type}`;
    clearTimeout(el._timer);
    el._timer = setTimeout(() => el.classList.remove("show"), 4000);
}

// ── View ───────────────────────────────────────────────────────

function switchView(viewId) {
    document.querySelectorAll(".view").forEach(v => v.classList.remove("active"));
    document.getElementById(viewId).classList.add("active");
}

// ── Signup ─────────────────────────────────────────────────────

document.getElementById("signupForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    const btn = document.getElementById("signupBtn");
    btn.disabled = true;
    btn.textContent = "Creating account…";

    try {
        const res = await fetch(`${API_BASE}/auth/signup`, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
                full_name: document.getElementById("signupName").value || null,
                email:     document.getElementById("signupEmail").value,
                password:  document.getElementById("signupPassword").value,
            })
        });

        const data = await res.json();
        if (!res.ok) {
            showMessage(data.detail || data.message || "Signup failed", "error");
            return;
        }

        token = data.token.access_token;
        localStorage.setItem("token", token);
        localStorage.setItem("user", JSON.stringify(data.user));
        localStorage.setItem("returningUser", "1");

        // Show welcome page with activate prompt
        const name = data.user.full_name || data.user.email.split("@")[0];
        document.getElementById("welcomeName").textContent = `Welcome, ${name}!`;
        switchView("welcomeView");

    } catch (err) {
        showMessage("Network error: " + err.message, "error");
    } finally {
        btn.disabled = false;
        btn.textContent = "Create Account";
    }
});

// ── Password Login ─────────────────────────────────────────────

document.getElementById("loginForm").addEventListener("submit", async (e) => {
    e.preventDefault();
    const btn = document.getElementById("loginBtn");
    btn.disabled = true;
    btn.textContent = "Signing in…";

    try {
        const res = await fetch(`${API_BASE}/auth/login`, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
                email:    document.getElementById("loginEmail").value,
                password: document.getElementById("loginPassword").value,
            })
        });

        const data = await res.json();
        if (!res.ok) {
            const errMsg = typeof data.detail === "string" ? data.detail
                         : typeof data.message === "string" ? data.message
                         : "Invalid email or password";
            showMessage(errMsg, "error");
            return;
        }

        token = data.token.access_token;
        localStorage.setItem("token", token);
        localStorage.setItem("user", JSON.stringify(data.user));
        localStorage.setItem("returningUser", "1");
        showMessage("Welcome back!", "success");
        loadDashboard();

    } catch (err) {
        showMessage("Network error: " + err.message, "error");
    } finally {
        btn.disabled = false;
        btn.textContent = "Sign In";
    }
});

// ── Login view helpers ─────────────────────────────────────────

function showLoginPicker() {
    stopStream(loginStream);
    loginStream = null;
    document.getElementById("loginPicker").style.cssText   = "display:block";
    document.getElementById("faceScanPanel").style.cssText = "display:none";
    document.getElementById("passwordPanel").style.cssText = "display:none";
    document.getElementById("faceScanStatus").textContent  = "Scanning your face…";
    document.getElementById("loginVideo").style.display    = "none";
}

function showPasswordLogin() {
    stopStream(loginStream);
    loginStream = null;
    document.getElementById("loginPicker").style.display   = "none";
    document.getElementById("faceScanPanel").style.display = "none";
    document.getElementById("passwordPanel").style.display = "block";
}

function cancelFaceLogin() {
    showLoginPicker();
}

// ── Face Login ─────────────────────────────────────────────────

async function showFaceLogin() {
    document.getElementById("loginPicker").style.display   = "none";
    document.getElementById("passwordPanel").style.display = "none";
    document.getElementById("faceScanPanel").style.display = "block";
    document.getElementById("faceScanStatus").textContent  = "Accessing camera…";

    try {
        loginStream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "user" } });
        const video = document.getElementById("loginVideo");
        video.srcObject = loginStream;
        video.style.display = "block"; // show small preview

        document.getElementById("faceScanStatus").textContent = "Hold still — scanning your face…";
        await new Promise(r => setTimeout(r, 1800));

        // Capture frame
        const canvas = document.getElementById("loginCanvas");
        canvas.width  = video.videoWidth  || 640;
        canvas.height = video.videoHeight || 480;
        canvas.getContext("2d").drawImage(video, 0, 0, canvas.width, canvas.height);
        video.style.display = "none";
        stopStream(loginStream);
        loginStream = null;

        document.getElementById("faceScanStatus").textContent = "Verifying…";

        const controller = new AbortController();
        const timeout = setTimeout(() => controller.abort(), 15000);
        const res = await fetch(`${API_BASE}/auth/biometric/login`, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ image_data: canvas.toDataURL("image/jpeg") }),
            signal: controller.signal
        });
        clearTimeout(timeout);

        const data = await res.json();

        if (!res.ok) {
            showMessage("Face not recognised. Try again or use your password.", "error");
            showLoginPicker();
            return;
        }

        token = data.token.access_token;
        localStorage.setItem("token", token);
        localStorage.setItem("user", JSON.stringify(data.user));
        localStorage.setItem("returningUser", "1");
        showMessage("Welcome back!", "success");
        loadDashboard();

    } catch (err) {
        stopStream(loginStream);
        loginStream = null;
        if (err.name === "NotAllowedError") {
            showMessage("Camera access denied — please use password.", "error");
            showPasswordLogin();
        } else if (err.name === "AbortError") {
            showMessage("Scan timed out — please try again or use password.", "error");
            showLoginPicker();
        } else {
            showMessage("Scan failed — please use password.", "error");
            showPasswordLogin();
        }
    }
}

// ── Activate Face Login ────────────────────────────────────────

async function startActivation() {
    document.getElementById("activateIdle").style.display     = "none";
    document.getElementById("activateScanning").style.display = "block";
    document.getElementById("activateDone").style.display     = "none";
    document.getElementById("activateStatus").textContent     = "Accessing camera…";

    try {
        enrollStream = await navigator.mediaDevices.getUserMedia({ video: { facingMode: "user" } });
        const video = document.getElementById("enrollVideo");
        video.srcObject = enrollStream;
        video.style.display = "block"; // show small preview

        document.getElementById("activateStatus").textContent = "Hold still — scanning your face…";
        await new Promise(r => setTimeout(r, 1800));

        // Capture frame
        const canvas = document.getElementById("enrollCanvas");
        canvas.width  = video.videoWidth  || 640;
        canvas.height = video.videoHeight || 480;
        canvas.getContext("2d").drawImage(video, 0, 0, canvas.width, canvas.height);
        video.style.display = "none";
        stopStream(enrollStream);
        enrollStream = null;

        document.getElementById("activateStatus").textContent = "Registering your face…";

        const res = await fetch(`${API_BASE}/auth/biometric/enroll`, {
            method: "POST",
            headers: {
                "Content-Type": "application/json",
                "Authorization": `Bearer ${token}`
            },
            body: JSON.stringify({ label: "primary", image_data: canvas.toDataURL("image/jpeg") })
        });

        const data = await res.json();

        if (!res.ok) {
            showMessage(data.detail || data.message || "Activation failed", "error");
            resetActivateUI();
            return;
        }

        // Show done state
        document.getElementById("activateScanning").style.display = "none";
        document.getElementById("activateDone").style.display     = "block";

    } catch (err) {
        stopStream(enrollStream);
        enrollStream = null;
        if (err.name === "NotAllowedError") {
            showMessage("Camera access denied. Please allow camera permission and try again.", "error");
        } else {
            showMessage("Activation failed: " + err.message, "error");
        }
        resetActivateUI();
    }
}

function resetActivateUI() {
    document.getElementById("activateIdle").style.display     = "block";
    document.getElementById("activateScanning").style.display = "none";
    document.getElementById("activateDone").style.display     = "none";
    document.getElementById("activateBtn").disabled = false;
}

// ── Dashboard ──────────────────────────────────────────────────

function loadDashboard() {
    if (!token) { switchView("loginView"); showLoginPicker(); return; }

    let user = null;
    try { user = JSON.parse(localStorage.getItem("user")); } catch {}
    if (!user) { switchView("loginView"); showLoginPicker(); return; }

    const name     = user.full_name || user.email.split("@")[0];
    const initials = name.split(" ").map(w => w[0]).join("").slice(0, 2).toUpperCase();
    const joined   = user.created_at
        ? "Member since " + new Date(user.created_at).toLocaleDateString(undefined, { year:"numeric", month:"long" })
        : "Member";

    document.getElementById("userAvatar").textContent      = initials;
    document.getElementById("dashName").textContent        = name;
    document.getElementById("dashEmail").textContent       = user.email;
    document.getElementById("dashEmailDetail").textContent = user.email;
    document.getElementById("dashJoined").textContent      = joined;

    switchView("dashboardView");
}

function goToDashboard()       { loadDashboard(); }
function goToManageBiometric() { loadEnrollments(); switchView("manageView"); }

// ── Manage Enrollments ─────────────────────────────────────────

async function loadEnrollments() {
    const list = document.getElementById("enrollmentsList");
    list.innerHTML = "<li style='color:#6b7280;font-size:14px;padding:8px 0;'>Loading…</li>";

    try {
        const res  = await fetch(`${API_BASE}/biometric/enrollments`, {
            headers: { "Authorization": `Bearer ${token}` }
        });
        const data = await res.json();
        list.innerHTML = "";

        if (!data.enrollments?.length) {
            list.innerHTML = `<li style="color:#6b7280;font-size:14px;padding:12px 0;text-align:center;">No face enrollments yet.</li>`;
            return;
        }

        data.enrollments.forEach(e => {
            const date = new Date(e.created_at).toLocaleDateString(undefined, { year:"numeric", month:"short", day:"numeric" });
            const li = document.createElement("li");
            li.innerHTML = `
                <div class="enrollment-icon">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 3a9 9 0 0 1 9 9"/><circle cx="12" cy="12" r="3"/><path d="M3 12a9 9 0 0 1 9-9"/></svg>
                </div>
                <div class="enrollment-info"><strong>${e.label}</strong><small>Enrolled ${date}</small></div>
                <span class="badge ${e.is_active ? "active" : "inactive"}">${e.is_active ? "Active" : "Inactive"}</span>
                <button class="btn-delete" onclick="deleteEnrollment(${e.id})">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/></svg>
                </button>`;
            list.appendChild(li);
        });
    } catch (err) {
        showMessage("Error loading enrollments: " + err.message, "error");
    }
}

async function deleteEnrollment(id) {
    if (!confirm("Remove this face enrollment?")) return;
    try {
        const res  = await fetch(`${API_BASE}/biometric/enrollments/${id}`, {
            method: "DELETE",
            headers: { "Authorization": `Bearer ${token}` }
        });
        const data = await res.json();
        if (res.ok) { showMessage("Enrollment removed", "success"); loadEnrollments(); }
        else         { showMessage(data.message || "Delete failed", "error"); }
    } catch (err) {
        showMessage("Network error: " + err.message, "error");
    }
}

// ── Logout ─────────────────────────────────────────────────────

function logout() {
    stopStream(loginStream);
    stopStream(enrollStream);
    loginStream = enrollStream = null;
    localStorage.removeItem("token");
    localStorage.removeItem("user");
    token = null;
    switchView("loginView");
    showLoginPicker();
    showMessage("Signed out", "success");
}

// ── Helpers ────────────────────────────────────────────────────

function stopStream(stream) {
    if (stream) stream.getTracks().forEach(t => t.stop());
}

function togglePasswordVisibility(inputId, btn) {
    const input = document.getElementById(inputId);
    const isHidden = input.type === "password";
    input.type = isHidden ? "text" : "password";
    btn.innerHTML = isHidden
        ? `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" width="18" height="18"><path d="M17.94 17.94A10.07 10.07 0 0 1 12 20c-7 0-11-8-11-8a18.45 18.45 0 0 1 5.06-5.94"/><path d="M9.9 4.24A9.12 9.12 0 0 1 12 4c7 0 11 8 11 8a18.5 18.5 0 0 1-2.16 3.19"/><line x1="1" y1="1" x2="23" y2="23"/></svg>`
        : `<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" width="18" height="18"><path d="M1 12s4-8 11-8 11 8 11 8-4 8-11 8-11-8-11-8z"/><circle cx="12" cy="12" r="3"/></svg>`;
}

function checkSignupPassword(input) {
    const hint = document.getElementById("signupPasswordHint");
    if (input.value.length === 0) {
        hint.textContent = "";
    } else if (input.value.length < 8) {
        hint.textContent = "Password is too short (minimum 8 characters)";
        hint.className = "field-hint error";
    } else {
        hint.textContent = "Looks good";
        hint.className = "field-hint success";
    }
}

// ── Init ───────────────────────────────────────────────────────

window.addEventListener("load", () => {
    if (token) {
        loadDashboard();
    } else if (localStorage.getItem("returningUser")) {
        switchView("loginView");
        showLoginPicker();
    } else {
        switchView("signupView");
    }
});
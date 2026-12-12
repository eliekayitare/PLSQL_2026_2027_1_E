/* ============================================================
   COMMODITYIQ - SHARED AUTHENTICATION UTILITIES
   Loaded on every protected page.
   ============================================================ */

(function () {

    // --------------------------------------------------------
    // Load session info and populate the topbar.
    // --------------------------------------------------------

    async function loadSessionInfo() {
        try {
            const response = await fetch("/api/session", {
                headers: { "Accept": "application/json" },
            });

            if (response.status === 401) {
                window.location.href = "/login";
                return;
            }

            if (!response.ok) return;

            const data = await response.json();

            if (!data.authenticated) {
                window.location.href = "/login";
                return;
            }

            const nameEl   = document.getElementById("userDisplayName");
            const avatarEl = document.getElementById("userAvatar");

            if (nameEl && data.full_name) {
                nameEl.textContent = data.full_name;
            }

            if (avatarEl && data.full_name) {
                // Build initials from full name (up to 2 characters).
                const parts    = data.full_name.trim().split(/\s+/);
                const initials = parts.length >= 2
                    ? parts[0][0] + parts[parts.length - 1][0]
                    : parts[0].slice(0, 2);
                avatarEl.textContent = initials.toUpperCase();
            }

        } catch {
            // Network error — do not redirect; page may still work.
        }
    }


    // --------------------------------------------------------
    // Sign-out button.
    // --------------------------------------------------------

    function attachSignOut() {
        const btn = document.getElementById("signOutBtn");

        if (!btn) return;

        btn.addEventListener("click", async () => {
            btn.disabled = true;

            try {
                await fetch("/logout", {
                    method: "POST",
                    headers: { "Accept": "application/json" },
                });
            } catch {
                // Ignore network errors — redirect anyway.
            }

            window.location.href = "/login";
        });
    }


    // --------------------------------------------------------
    // Intercept fetch globally to redirect on 401.
    // Installed immediately at parse time — before any
    // DOMContentLoaded handler in app.js or market.js fires.
    // --------------------------------------------------------

    const _nativeFetch = window.fetch.bind(window);

    window.fetch = async function (input, init) {
        const response = await _nativeFetch(input, init);

        // Only redirect on 401 for same-origin API calls.
        if (
            response.status === 401 &&
            typeof input === "string" &&
            input.startsWith("/api/")
        ) {
            window.location.href = "/login";
        }

        return response;
    };


    // --------------------------------------------------------
    // DOM-dependent operations: session display and sign-out.
    // These require the DOM to be ready.
    // --------------------------------------------------------

    if (document.readyState === "loading") {
        document.addEventListener("DOMContentLoaded", () => {
            loadSessionInfo();
            attachSignOut();
        });
    } else {
        loadSessionInfo();
        attachSignOut();
    }

}());

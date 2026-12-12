// Chart variables to store the chart instances so we can destroy them before redrawing
let chart1 = null, chart3 = null, pieChart = null, hoursChart = null, qualityChart = null;

// Run when the page loads
window.onload = function() {
    if (document.getElementById('load-report')) loadReport();
    if (document.querySelector('.city-dropdown')) populateCities();
    if (document.getElementById('data-quality')) loadDataQuality();
};

// Fill all dropdowns with city names
async function populateCities() {
    try {
        const res = await fetch('/api/cities');
        const cities = await res.json();
        const dropdowns = document.querySelectorAll('.city-dropdown');
        dropdowns.forEach(dropdown => {
            dropdown.innerHTML = ''; 
            cities.forEach(city => {
                const option = document.createElement('option');
                option.value = city;
                option.text = city.charAt(0).toUpperCase() + city.slice(1);
                dropdown.appendChild(option);
            });
        });
    } catch (e) { console.error("Could not load cities", e); }
}

// Helper function to get the AQI category and color
function getAQICategory(aqi) {
    if (aqi <= 50) return { text: "Good", color: "#2ecc71" };
    if (aqi <= 100) return { text: "Moderate", color: "#f1c40f" };
    if (aqi <= 150) return { text: "Unhealthy for Sensitive", color: "#e67e22" };
    if (aqi <= 200) return { text: "Unhealthy", color: "#e74c3c" };
    return { text: "Hazardous", color: "#8e44ad" };
}

// Load the Data Quality Report numbers and chart
async function loadDataQuality() {
    try {
        const res = await fetch('/api/data_quality'); const data = await res.json();
        if(document.getElementById('dq-total')) {
            document.getElementById('dq-total').innerText = data.total.toLocaleString();
            document.getElementById('dq-accepted').innerText = data.accepted.toLocaleString();
            document.getElementById('dq-rejected').innerText = data.rejected.toLocaleString();
        }
        if(document.getElementById('quality-chart')) {
            if(qualityChart) qualityChart.destroy();
            qualityChart = new Chart(document.getElementById('quality-chart'), {
                type: 'bar',
                data: { labels: data.reasons_labels, datasets: [{ label: 'Rejected Rows', data: data.reasons_values, backgroundColor: '#e74c3c' }] },
                options: { plugins: { legend: { display: false } }, scales: { y: { beginAtZero: true } } }
            });
        }
    } catch (e) { console.error("Data quality error:", e); }
}

// Load the Audit Log for Admin
async function loadAuditLog() {
    try {
        const res = await fetch('/api/admin/audit_log'); const data = await res.json();
        const tbody = document.getElementById('audit-log-body');
        if(!tbody) return;
        tbody.innerHTML = '';
        data.forEach(log => {
            let actionColor = log.action === 'DELETE' ? 'red' : (log.action === 'UPDATE' ? '#2980b9' : 'green');
            tbody.innerHTML += `<tr style="border-bottom: 1px solid #eee;">
                <td style="padding:10px;">${log.id}</td>
                <td style="padding:10px;">${log.table.toUpperCase()}</td>
                <td style="padding:10px; font-weight:bold; color:${actionColor};">${log.action}</td>
                <td style="padding:10px;">${log.user}</td>
                <td style="padding:10px;">${log.time}</td>
            </tr>`;
        });
    } catch (e) { console.error("Audit log error:", e); }
}

// Load the DDL Log for Admin
async function loadDdlLog() {
    try {
        const res = await fetch('/api/admin/ddl_log'); const data = await res.json();
        const tbody = document.getElementById('ddl-log-body');
        if(!tbody) return;
        tbody.innerHTML = '';
        data.forEach(log => {
            let eventColor = log.event === 'CREATE' || log.event === 'INSERT' ? 'green' : 
                             (log.event === 'ALTER' || log.event === 'UPDATE' ? '#2980b9' : 'red');
            tbody.innerHTML += `<tr style="border-bottom: 1px solid #eee;">
                <td style="padding:10px;">${log.id}</td>
                <td style="padding:10px;">${log.user}</td>
                <td style="padding:10px; font-weight:bold; color:${eventColor};">${log.event}</td>
                <td style="padding:10px;">${log.object}</td>
                <td style="padding:10px;">${log.time}</td>
            </tr>`;
        });
    } catch (e) { console.error("DDL log error:", e); }
}

// Load the latest data load report
async function loadReport() {
    const res = await fetch('/api/report'); const data = await res.json();
    const div = document.getElementById('load-report');
    if(data.message) { div.innerText = data.message; return; }
    div.innerHTML = `
        <p><strong>Data Range:</strong> From <code>${data.start}</code> to <code>${data.end}</code></p>
        <p><strong>Total Rows in Database:</strong> ${data.rows}</p>
        <p><strong>Last Download Time:</strong> ${data.time}</p>
    `;
}

// Load Alerts
async function loadAlerts() {
    const city = document.getElementById('alert-city-filter').value;
    const tbody = document.querySelector('#alert-table tbody');
    const isOfficer = document.body.innerHTML.includes('Officer Data Operations') || document.body.innerHTML.includes('System Health');
    
    tbody.innerHTML = '<tr><td colspan="6">Loading...</td></tr>';
    
    try {
        const res = await fetch(`/api/alerts?city=${city}`); 
        const data = await res.json();
        tbody.innerHTML = '';
        
        if(data.length === 0) {
            tbody.innerHTML = '<tr><td colspan="6">No alerts found.</td></tr>';
            return;
        }

        data.forEach(alert => {
            let badgeColor = alert.severity === 'emergency' ? '#8e44ad' : '#e74c3c';
            let categoryBadge = `<span style="background:${badgeColor}; color:white; padding:3px 8px; border-radius:10px; font-size:12px;">${alert.severity.toUpperCase()}</span>`;
            let actionBtns = '';
            if (isOfficer) {
                actionBtns = `<td style="display:flex; gap:5px;">
                    <button onclick="alertAction(${alert.id}, 'approve')" style="background:#2980b9; color:white; padding:5px; font-size:12px;">Approve</button>
                    <button onclick="alertAction(${alert.id}, 'block')" style="background:#e67e22; color:white; padding:5px; font-size:12px;">Block</button>
                    <button onclick="alertAction(${alert.id}, 'delete')" style="background:#c0392b; color:white; padding:5px; font-size:12px;">Delete</button>
                </td>`;
            }
            let statusColor = alert.status === 'active' ? 'green' : (alert.status === 'blocked' ? 'red' : 'blue');
            tbody.innerHTML += `<tr>
                <td><strong>${alert.city.toUpperCase()}</strong></td>
                <td>${categoryBadge}</td>
                <td>${alert.message}</td>
                <td>${alert.time}</td>
                <td style="color:${statusColor}; font-weight:bold;">${alert.status.toUpperCase()}</td>
                ${actionBtns}
            </tr>`;
        });
    } catch(e) { tbody.innerHTML = '<tr><td colspan="6" style="color:red;">Network Error</td></tr>'; }
}

// Handle Alert actions (Approve, Block, Delete)
async function alertAction(alertId, action) {
    if(action === 'delete' && !confirm("Are you sure you want to delete this alert?")) return;
    const res = await fetch('/api/alert_action', { method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify({alert_id: alertId, action: action}) });
    const data = await res.json();
    alert(data.result);
    loadAlerts(); 
    if(document.getElementById('audit-log-body')) loadAuditLog(); 
}

// Load Predictions (Future Only)
async function loadPredictions() {
    const res = await fetch('/api/predictions'); const data = await res.json();
    const tbody = document.querySelector('#prediction-table tbody');
    const isOfficer = document.body.innerHTML.includes('Officer Data Operations') || document.body.innerHTML.includes('System Health');
    
    tbody.innerHTML = '';
    data.forEach(p => {
        const cat = getAQICategory(p.aqi);
        let actionBtns = '';
        if (isOfficer) {
            actionBtns = `<td><button onclick="predictionAction(${p.id}, 'delete')" style="background:#c0392b; color:white; padding:5px; font-size:12px;">Delete</button></td>`;
        }
        tbody.innerHTML += `<tr>
            <td><strong>${p.city.toUpperCase()}</strong></td>
            <td style="color:${cat.color}; font-weight:bold;">${p.aqi} (${cat.text})</td>
            <td>${p.time}</td>
            ${actionBtns}
        </tr>`;
    });
}

// Handle Prediction actions (Delete)
async function predictionAction(predId, action) {
    if(action === 'delete' && !confirm("Are you sure you want to delete this prediction?")) return;
    const res = await fetch('/api/prediction_action', { method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify({prediction_id: predId, action: action}) });
    const data = await res.json();
    alert(data.result);
    loadPredictions(); 
}

// Charts
async function loadQ1() {
    const res = await fetch('/api/q1'); const data = await res.json();
    if(chart1) chart1.destroy();
    chart1 = new Chart(document.getElementById('q1-chart'), {
        type: 'bar', data: { labels: data.cities, datasets: [{ label: 'Avg PM2.5', data: data.values, backgroundColor: '#3498db' }] }
    });
}

async function loadQ3() {
    const city = document.getElementById('q3-city-filter').value;
    const res = await fetch(`/api/q3?city=${city}`); const data = await res.json();
    if(chart3) chart3.destroy();
    chart3 = new Chart(document.getElementById('q3-chart'), {
        type: 'bar', data: { labels: ['Winter', 'Summer'], datasets: [{ label: 'Avg AQI', data: [data.winter, data.summer], backgroundColor: ['#4bc0c0', '#ff9f40'] }] }
    });
}

async function loadPieChart() {
    const city = document.getElementById('q4-city-filter').value;
    const res = await fetch(`/api/pie_chart?city=${city}`); const data = await res.json();
    if(pieChart) pieChart.destroy();
    pieChart = new Chart(document.getElementById('pie-chart'), {
        type: 'pie',
        data: { labels: Object.keys(data), datasets: [{ data: Object.values(data), backgroundColor: ['#2ecc71', '#f1c40f', '#e67e22', '#e74c3c', '#8e44ad'] }] }
    });
}

async function loadHoursChart() {
    const city = document.getElementById('q5-city-filter').value;
    const res = await fetch(`/api/new_charts?city=${city}`); const data = await res.json();
    if(hoursChart) hoursChart.destroy();
    hoursChart = new Chart(document.getElementById('hours-chart'), {
        type: 'line', data: { labels: data.hours_labels, datasets: [{ label: 'Avg AQI by Hour', data: data.hours_values, borderColor: '#e74c3c', fill: false }] }
    });
}

// Action: Run Data Cleaning
async function runCleaning() {
    const res = await fetch('/api/clean_data', { method: 'POST' });
    const data = await res.json();
    document.getElementById('clean-result').innerText = data.result;
    loadReport(); 
    loadDataQuality();
}

// Admin: Load Users (With Delete Button)
async function loadAdminUsers() {
    try {
        const res = await fetch('/api/admin/users'); 
        const users = await res.json();
        const tbody = document.getElementById('admin-users-body');
        
        if(!tbody) return; 
        tbody.innerHTML = '';
        
        users.forEach(user => {
            const isActive = user.status === 'active';
            const btnText = isActive ? 'Deactivate' : 'Activate';
            const btnColor = isActive ? '#e74c3c' : '#27ae60';
            
            const tr = document.createElement('tr');
            tr.innerHTML = `
                <td style="padding:10px;">${user.id}</td>
                <td>${user.name}</td>
                <td>${user.username}</td>
                <td>${user.role}</td>
                <td style="color: ${isActive ? 'green' : 'red'}; font-weight:bold;">${user.status}</td>
                <td style="display:flex; gap:5px;">
                    <button class="toggle-btn" style="background:${btnColor}; color:white; padding:5px; border:none; border-radius:3px; cursor:pointer;">
                        ${btnText}
                    </button>
                    <button class="delete-btn" style="background:#555; color:white; padding:5px; border:none; border-radius:3px; cursor:pointer;">
                        Delete
                    </button>
                </td>
            `;
            
            tr.querySelector('.toggle-btn').onclick = function() {
                toggleUser(user.id, isActive ? 'inactive' : 'active', 'toggle');
            };
            
            tr.querySelector('.delete-btn').onclick = function() {
                if(confirm("Are you sure you want to permanently delete this user?")) {
                    toggleUser(user.id, null, 'delete');
                }
            };
            
            tbody.appendChild(tr);
        });
    } catch (e) {
        console.error("Error loading users:", e);
    }
}

// Admin: Add User
async function addUser() {
    const full_name = document.getElementById('new-user-name').value;
    const username = document.getElementById('new-user-username').value;
    const email = document.getElementById('new-user-email').value;
    const role_id = document.getElementById('new-user-role').value;

    if(!full_name || !username || !email) {
        alert("Please fill in all fields.");
        return;
    }

    try {
        const res = await fetch('/api/admin/add_user', {
            method: 'POST',
            headers: {'Content-Type': 'application/json'},
            body: JSON.stringify({full_name, username, email, role_id})
        });
        const data = await res.json();
        alert(data.result);
        
        document.getElementById('new-user-name').value = '';
        document.getElementById('new-user-username').value = '';
        document.getElementById('new-user-email').value = '';
        
        loadAdminUsers();
        loadAdminHealth();
    } catch(e) {
        alert("Network Error: Could not add user.");
    }
}

// Admin: Load KPIs
async function loadAdminHealth() {
    const res = await fetch('/api/admin/health'); const data = await res.json();
    if(document.getElementById('kpi-users')) {
        document.getElementById('kpi-users').innerText = data.active_users;
        document.getElementById('kpi-readings').innerText = data.total_readings;
        document.getElementById('kpi-alerts').innerText = data.total_alerts;
        document.getElementById('kpi-audits').innerText = data.total_audits;
    }
}

// Admin: Toggle User Status or Delete User
async function toggleUser(userId, newStatus, action) {
    try {
        const res = await fetch('/api/admin/toggle_user', { 
            method: 'POST', 
            headers: {'Content-Type': 'application/json'}, 
            body: JSON.stringify({user_id: userId, status: newStatus, action: action}) 
        });
        const data = await res.json();
        alert(data.result);
        loadAdminUsers(); 
        loadAdminHealth();
    } catch (e) {
        alert("Network Error: Could not update user.");
    }
}

// AI Chatbot logic
async function askAI() {
    const question = document.getElementById('ai-input').value;
    if(!question) return;
    const history = document.getElementById('chat-history');
    history.innerHTML += `<p><strong>You:</strong> ${question}</p>`;
    document.getElementById('ai-input').value = '';
    history.innerHTML += `<p id="ai-loading"><em>AI is thinking...</em></p>`;
    history.scrollTop = history.scrollHeight;
    
    const res = await fetch('/api/ask-ai', { method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify({question}) });
    const data = await res.json();
    document.getElementById('ai-loading').remove();
    history.innerHTML += `<p><strong>AI:</strong> ${data.answer}</p>`;
    history.scrollTop = history.scrollHeight;
}
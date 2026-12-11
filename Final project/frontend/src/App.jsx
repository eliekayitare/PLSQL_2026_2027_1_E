
import { BrowserRouter, Routes, Route, Navigate } from 'react-router-dom'

import { AuthProvider, useAuth } from './context/AuthContext'

import Sidebar from './components/Sidebar'
import Navbar from './components/Navbar'

import Login from './pages/Login'
import Dashboard from './pages/Dashboard'
import Appointments from './pages/Appointments'
import QueueManagement from './pages/QueueManagement'
import Analytics from './pages/Analytics'
import Predictions from './pages/Predictions'
import AIAssistant from './pages/AIAssistant'
import Settings from './pages/Settings'
import Notifications from './pages/Notifications'

import RoleProtectedRoute from './components/RoleProtectedRoute'

import './App.css'

function ProtectedLayout() {
  const { isAuthenticated } = useAuth()

  if (!isAuthenticated) {
    return <Navigate to="/login" replace />
  }

  return (
    <div className="app">
      <Sidebar />

      <main className="main-content">
        <Navbar />

        <div className="page-content">
          <Routes>
            <Route path="/" element={<Dashboard />} />
            <Route path="/appointments" element={<Appointments />} />
            <Route path="/queue" element={<QueueManagement />} />
            <Route
              path="/notifications"
              element={<Notifications />}
            />
            <Route
              path="/analytics"
              element={
                <RoleProtectedRoute allowedRoles={[1, 4]}>
                  <Analytics />
                </RoleProtectedRoute>
              }
            />

            <Route
              path="/predictions"
              element={
                <RoleProtectedRoute allowedRoles={[1, 4]}>
                  <Predictions />
                </RoleProtectedRoute>
              }
            />

            <Route
              path="/ai-assistant"
              element={
                <RoleProtectedRoute allowedRoles={[1, 2, 3, 4]}>
                  <AIAssistant />
                </RoleProtectedRoute>
              }
            />

            <Route
              path="/settings"
              element={
                <RoleProtectedRoute allowedRoles={[1]}>
                  <Settings />
                </RoleProtectedRoute>
              }
            />
          </Routes>
        </div>
      </main>
    </div>
  )
}

function App() {
  return (
    <AuthProvider>
      <BrowserRouter>
        <Routes>
          <Route path="/login" element={<Login />} />
          <Route path="/*" element={<ProtectedLayout />} />
        </Routes>
      </BrowserRouter>
    </AuthProvider>
  )
}

export default App

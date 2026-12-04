
import { useLocation, useNavigate } from 'react-router-dom'
import { useAuth } from '../context/AuthContext'

function Navbar() {
  const location = useLocation()
  const navigate = useNavigate()
  const { user, logout } = useAuth()

  const pageTitles = {
    '/': 'Dashboard',
    '/appointments': 'Appointments',
    '/queue': 'Queue Management',
    '/analytics': 'Analytics',
    '/predictions': 'Predictions',
    '/ai-assistant': 'AI Assistant',
    '/settings': 'Settings',
  }

  const currentTitle = pageTitles[location.pathname] || 'Dashboard'

  const roleNames = {
    1: 'Administrator',
    2: 'Receptionist',
    3: 'Doctor',
    4: 'Department Manager',
  }

  async function handleLogout() {
    await logout()
    navigate('/login', { replace: true })
  }

  return (
    <header className="topbar">
      <div>
        <h1>{currentTitle}</h1>
        <p>Hospital Digital Queue Management System</p>
      </div>

      <div className="user-profile">
        <div>
          <strong>{user?.username || 'User'}</strong>
          <p>{roleNames[user?.roleId] || 'Staff'}</p>
        </div>

        <div className="avatar">
          {(user?.username || 'U').charAt(0).toUpperCase()}
        </div>

        <button onClick={handleLogout} className="logout-button">
          Logout
        </button>
      </div>
    </header>
  )
}

export default Navbar

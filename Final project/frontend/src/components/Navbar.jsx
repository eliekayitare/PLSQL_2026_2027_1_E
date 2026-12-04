
import { useLocation } from 'react-router-dom'

function Navbar() {
  const location = useLocation()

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

  return (
    <header className="topbar">
      <div>
        <h1>{currentTitle}</h1>
        <p>Hospital Digital Queue Management System</p>
      </div>

      <div className="user-profile">
        <span>Administrator</span>
        <div className="avatar">A</div>
      </div>
    </header>
  )
}

export default Navbar

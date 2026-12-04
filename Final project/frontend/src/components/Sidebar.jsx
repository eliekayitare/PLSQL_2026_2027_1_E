
import { NavLink } from 'react-router-dom'

function Sidebar() {
  const menuItems = [
    { name: 'Dashboard', path: '/', icon: '⌂' },
    { name: 'Appointments', path: '/appointments', icon: '▣' },
    { name: 'Queue Management', path: '/queue', icon: '☷' },
    { name: 'Analytics', path: '/analytics', icon: '▥' },
    { name: 'Predictions', path: '/predictions', icon: '◈' },
    { name: 'AI Assistant', path: '/ai-assistant', icon: '✧' },
    { name: 'Settings', path: '/settings', icon: '⚙' },
  ]

  return (
    <aside className="sidebar">
      <div className="sidebar-brand">
        <h2>DQMS</h2>
        <p>Digital Queue Management</p>
      </div>

      <nav className="sidebar-nav">
        {menuItems.map((item) => (
          <NavLink
            key={item.path}
            to={item.path}
            end={item.path === '/'}
            className={({ isActive }) =>
              isActive ? 'nav-link active' : 'nav-link'
            }
          >
            <span>{item.icon}</span>
            {item.name}
          </NavLink>
        ))}
      </nav>
    </aside>
  )
}

export default Sidebar

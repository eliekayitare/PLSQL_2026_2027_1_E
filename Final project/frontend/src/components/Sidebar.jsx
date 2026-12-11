
import { NavLink } from 'react-router-dom'
import { useAuth } from '../context/AuthContext'

function Sidebar() {
  const { user } = useAuth()

  const roleId = Number(user?.roleId)

  const menuItems = [
    {
      name: 'Dashboard',
      path: '/',
      icon: '⌂',
      roles: [1, 2, 3, 4],
    },
    {
      name: 'Appointments',
      path: '/appointments',
      icon: '▣',
      roles: [1, 2, 3, 4],
    },
    {
      name: 'Queue Management',
      path: '/queue',
      icon: '☷',
      roles: [1, 2, 3, 4],
    },
    {
      name: 'Analytics',
      path: '/analytics',
      icon: '▥',
      roles: [1, 4],
    },
    {
      name: 'Predictions',
      path: '/predictions',
      icon: '◈',
      roles: [1, 4],
    },
    {
      name: 'AI Assistant',
      path: '/ai-assistant',
      icon: '✧',
      roles: [1, 2, 3, 4],
    },
    {
      name: 'Settings',
      path: '/settings',
      icon: '⚙',
      roles: [1],
    },
  ]

  const visibleMenuItems = menuItems.filter((item) =>
    item.roles.includes(roleId)
  )

  return (
    <aside className="sidebar">
      <div className="sidebar-brand">
        <h2>DQMS</h2>
        <p>Digital Queue Management</p>
      </div>

      <nav className="sidebar-nav">
        {visibleMenuItems.map((item) => (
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

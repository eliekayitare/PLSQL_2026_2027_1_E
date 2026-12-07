
import { useEffect, useRef, useState } from 'react'
import { useLocation, useNavigate } from 'react-router-dom'
import { useAuth } from '../context/AuthContext'

function Navbar() {
  const location = useLocation()
  const navigate = useNavigate()
  const { user, token, logout } = useAuth()

  const [notifications, setNotifications] = useState([])
  const [showNotifications, setShowNotifications] = useState(false)
  const [newNotification, setNewNotification] = useState(null)

  const knownNotificationIds = useRef(new Set())
  const firstFetch = useRef(true)

  const pageTitles = {
    '/': 'Dashboard',
    '/appointments': 'Appointments',
    '/queue': 'Queue Management',
    '/analytics': 'Analytics',
    '/predictions': 'Predictions',
    '/ai-assistant': 'AI Assistant',
    '/settings': 'Settings',
    '/notifications': 'Notifications',
  }

  const currentTitle = pageTitles[location.pathname] || 'Dashboard'

  const roleNames = {
    1: 'Administrator',
    2: 'Receptionist',
    3: 'Doctor',
    4: 'Department Manager',
  }

  useEffect(() => {
    if (!token) return

    let active = true

    async function fetchNotifications() {
      try {
        const response = await fetch(
          'http://localhost:5000/api/notifications',
          {
            headers: {
              Authorization: `Bearer ${token}`,
            },
          }
        )

        if (!response.ok) return

        const data = await response.json()
        if (!active) return

        const latestNotifications = data.notifications || []

        if (firstFetch.current) {
          latestNotifications.forEach((notification) => {
            knownNotificationIds.current.add(
              String(notification.NOTIFICATION_ID)
            )
          })

          firstFetch.current = false
        } else {
          const newNotifications = latestNotifications.filter(
            (notification) =>
              !knownNotificationIds.current.has(
                String(notification.NOTIFICATION_ID)
              )
          )

          if (newNotifications.length > 0) {
            setNewNotification(newNotifications[0])
          }

          latestNotifications.forEach((notification) => {
            knownNotificationIds.current.add(
              String(notification.NOTIFICATION_ID)
            )
          })
        }

        setNotifications(latestNotifications)
      } catch (error) {
        console.error('Notification error:', error)
      }
    }

    fetchNotifications()

    const interval = setInterval(fetchNotifications, 15000)

    return () => {
      active = false
      clearInterval(interval)
    }
  }, [token])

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

        <div className="notification-wrapper">
          <button
            className="notification-bell"
            onClick={() => setShowNotifications(!showNotifications)}
            aria-label="Toggle notifications"
          >
            <span className="bell-icon">♧</span>
            <span>Notifications</span>
            {notifications.length > 0 && (
              <span className="notification-count">
                {notifications.length}
              </span>
            )}
          </button>

          {showNotifications && (
            <div className="notification-panel">
              <div className="notification-panel-header">
                <h3>Notifications</h3>
                <button
                  className="notification-close"
                  onClick={() => setShowNotifications(false)}
                >
                  ×
                </button>
              </div>

              {notifications.length === 0 ? (
                <p className="notification-empty">
                  No notifications available.
                </p>
              ) : (
                notifications.map((notification) => (
                  <div
                    className="notification-item"
                    key={notification.NOTIFICATION_ID}
                  >
                    <strong>{notification.NOTIFICATION_TYPE.replace(/_/g, ' ')}</strong>
                    <p>{notification.NOTIFICATION_MESSAGE}</p>
                    <small>
                      {new Date(notification.NOTIFICATION_TIME).toLocaleString()}
                    </small>
                  </div>
                ))
              )}

              <button
                className="notification-view-all"
                onClick={() => {
                  setShowNotifications(false)
                  navigate('/notifications')
                }}
              >
                View all notifications
              </button>
            </div>
          )}
        </div>

        <div className="avatar">
          {(user?.username || 'U').charAt(0).toUpperCase()}
        </div>

        <button onClick={handleLogout} className="logout-button">
          Logout
        </button>
      </div>

      {newNotification && (
        <div className="notification-toast">
          <div className="toast-header">
            <strong>DQMS Notification</strong>
            <button
              onClick={() => setNewNotification(null)}
              aria-label="Close notification"
            >
              ×
            </button>
          </div>

          <p>{newNotification.NOTIFICATION_MESSAGE}</p>

          <small>
            {new Date(newNotification.NOTIFICATION_TIME).toLocaleTimeString()}
          </small>
        </div>
      )}
    </header>
  )
}

export default Navbar

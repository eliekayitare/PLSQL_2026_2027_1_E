
import { useEffect, useState } from 'react'
import { useAuth } from '../context/AuthContext'

function Notifications() {
  const [notifications, setNotifications] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const { token } = useAuth()

  useEffect(() => {
    const fetchNotifications = async () => {
      try {
        setLoading(true)
        setError('')

        const response = await fetch(
          'http://localhost:5000/api/notifications',
          {
            headers: {
              Authorization: `Bearer ${token}`
            }
          }
        )

        const data = await response.json()

        if (!response.ok) {
          throw new Error(data.message || 'Failed to load notifications.')
        }

        setNotifications(data.notifications || [])
      } catch (err) {
        setError(err.message)
      } finally {
        setLoading(false)
      }
    }

    if (token) {
      fetchNotifications()
    }
  }, [token])

  const getNotificationClass = (type) => {
    const classes = {
      CHECKED_IN: 'checked-in',
      CALLED: 'called',
      SERVICE_STARTED: 'service-started',
      SERVICE_COMPLETED: 'service-completed',
      SKIPPED: 'skipped'
    }

    return classes[type] || 'default'
  }

  if (loading) {
    return (
      <div className="notification-state">
        <div className="loading-spinner"></div>
        <p>Loading notifications...</p>
      </div>
    )
  }

  if (error) {
    return (
      <div className="notification-state notification-error">
        <h3>Unable to load notifications</h3>
        <p>{error}</p>
      </div>
    )
  }

  return (
    <div className="page-content">

      <div className="notifications-header">
        <div>
          <h1>Notifications</h1>
          <p>Stay updated with activities from the DQMS system.</p>
        </div>

        <div className="notification-count">
          {notifications.length} Notifications
        </div>
      </div>

      {notifications.length === 0 ? (
        <div className="notifications-empty">
          <div className="empty-notification-icon">🔔</div>
          <h3>No notifications yet</h3>
          <p>
            Notifications about queue activities will appear here.
          </p>
        </div>
      ) : (
        <div className="notifications-list">

          {notifications.map((notification) => (
            <div
              className="notification-card"
              key={notification.NOTIFICATION_ID}
            >
              <div className="notification-card-header">

                <span
                  className={`notification-type ${getNotificationClass(
                    notification.NOTIFICATION_TYPE
                  )}`}
                >
                  {notification.NOTIFICATION_TYPE.replace(/_/g, ' ')}
                </span>

                <span className="notification-time">
                  {new Date(
                    notification.NOTIFICATION_TIME
                  ).toLocaleString()}
                </span>

              </div>

              <p className="notification-message">
                {notification.NOTIFICATION_MESSAGE}
              </p>

              <div className="notification-details">

                <div>
                  <span>Queue Number</span>
                  <strong>
                    {notification.QUEUE_NUMBER || 'N/A'}
                  </strong>
                </div>

                <div>
                  <span>Patient</span>
                  <strong>
                    {notification.PATIENT_NAME || 'N/A'}
                  </strong>
                </div>

                <div>
                  <span>Queue Status</span>
                  <strong>
                    {notification.QUEUE_STATUS || 'N/A'}
                  </strong>
                </div>

              </div>
            </div>
          ))}

        </div>
      )}

    </div>
  )
}

export default Notifications

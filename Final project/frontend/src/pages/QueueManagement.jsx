
import { useEffect, useState } from 'react'
import { useAuth } from '../context/AuthContext'

function QueueManagement() {
  const [queue, setQueue] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const { token } = useAuth()

  useEffect(() => {
    const fetchQueue = async () => {
      try {
        const response = await fetch('http://localhost:5000/api/queue', {
          headers: {
            Authorization: `Bearer ${token}`
          }
        })

        if (!response.ok) {
          throw new Error('Failed to retrieve queue records')
        }

        const data = await response.json()
        setQueue(data.queue)
      } catch (err) {
        setError(err.message)
      } finally {
        setLoading(false)
      }
    }

    fetchQueue()
  }, [token])

  const formatDate = (date) => {
    return date ? new Date(date).toLocaleString() : '—'
  }

  if (loading) {
    return <div className="page-content">Loading queue...</div>
  }

  if (error) {
    return <div className="page-content error-message">{error}</div>
  }

  return (
    <div className="page-content">
      <div className="page-heading">
        <div>
          <h2>Queue Management</h2>
          <p>Monitor patient queue records from Oracle.</p>
        </div>

        <div className="appointment-count">
          {queue.length} records
        </div>
      </div>

      <div className="content-card">
        <div className="table-container">
          <table className="appointments-table">
            <thead>
              <tr>
                <th>Queue ID</th>
                <th>Queue Number</th>
                <th>Patient</th>
                <th>Service</th>
                <th>Check-in Time</th>
                <th>Status</th>
              </tr>
            </thead>

            <tbody>
              {queue.map((ticket) => (
                <tr key={ticket.QUEUE_ID}>
                  <td>{ticket.QUEUE_ID}</td>
                  <td>{ticket.QUEUE_NUMBER}</td>

                  <td>
                    {ticket.PATIENT_FIRST_NAME}{' '}
                    {ticket.PATIENT_LAST_NAME}
                  </td>

                  <td>{ticket.SERVICE_NAME || 'Not assigned'}</td>

                  <td>{formatDate(ticket.CHECK_IN_TIME)}</td>

                  <td>
                    <span className="status-badge">
                      {ticket.QUEUE_STATUS}
                    </span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>

          {queue.length === 0 && (
            <p className="empty-message">No queue records found.</p>
          )}
        </div>
      </div>
    </div>
  )
}

export default QueueManagement

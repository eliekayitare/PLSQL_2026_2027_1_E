
import { useEffect, useState } from 'react'
import { useAuth } from '../context/AuthContext'

function QueueManagement() {
  const [queue, setQueue] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [appointmentId, setAppointmentId] = useState('')
  const [message, setMessage] = useState('')
  const [submitting, setSubmitting] = useState(false)

  const [calling, setCalling] = useState(false)
  const [starting, setStarting] = useState(false)
  const [completing, setCompleting] = useState(false)
  const [skippingQueueId, setSkippingQueueId] = useState(null)
  const [skipReasons, setSkipReasons] = useState({})

  const { token, user } = useAuth()
  
  console.log('Logged-in user:', user)
  console.log('Queue data:', queue)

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
      setError('')
    } catch (err) {
      setError(err.message)
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => {
    fetchQueue()
  }, [token])

  const handleCheckIn = async (e) => {
    e.preventDefault()
    setMessage('')
    setError('')
    setSubmitting(true)

    try {
      const response = await fetch(
        'http://localhost:5000/api/queue/check-in',
        {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${token}`
          },
          body: JSON.stringify({
            appointmentId: Number(appointmentId)
          })
        }
      )

      const data = await response.json()

      if (!response.ok) {
        throw new Error(data.message || 'Check-in failed.')
      }

      setMessage(
        `Patient checked in successfully. Queue number: ${data.queueNumber}`
      )

      setAppointmentId('')
      await fetchQueue()
    } catch (err) {
      setError(err.message)
    } finally {
      setSubmitting(false)
    }
  }

  const handleCallNext = async () => {
  setMessage('')
  setError('')
  setCalling(true)

  try {
    const response = await fetch(
      'http://localhost:5000/api/queue/call-next',
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`
        }
      }
    )

    const data = await response.json()

    if (!response.ok) {
      throw new Error(data.message || 'Unable to call next patient.')
    }

    setMessage(
      `Patient called successfully. Queue ID: ${data.queueId}`
    )

    await fetchQueue()
  } catch (err) {
    setError(err.message)
  } finally {
    setCalling(false)
  }
}

const handleStartService = async (queueId) => {
  setMessage('')
  setError('')
  setStarting(true)

  try {
    const response = await fetch(
      'http://localhost:5000/api/queue/start-service',
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`
        },
        body: JSON.stringify({ queueId })
      }
    )

    const data = await response.json()

    if (!response.ok) {
      throw new Error(data.message || 'Unable to start service.')
    }

    setMessage(`Service started successfully for queue ${queueId}.`)
    await fetchQueue()

  } catch (err) {
    setError(err.message)
  } finally {
    setStarting(false)
  }
}

const handleCompleteService = async (queueId) => {
  setMessage('')
  setError('')
  setCompleting(true)

  try {
    const response = await fetch(
      'http://localhost:5000/api/queue/complete-service',
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`
        },
        body: JSON.stringify({ queueId })
      }
    )

    const data = await response.json()

    if (!response.ok) {
      throw new Error(data.message || 'Unable to complete service.')
    }

    setMessage(`Service completed successfully for queue ${queueId}.`)
    await fetchQueue()

  } catch (err) {
    setError(err.message)
  } finally {
    setCompleting(false)
  }
}

const handleSkipPatient = async (queueId) => {
  const remarks = skipReasons[queueId]?.trim()

  if (!remarks) {
    setError('Please enter a reason for skipping this patient.')
    return
  }

  setMessage('')
  setError('')
  setSkippingQueueId(queueId)

  try {
    const response = await fetch(
      'http://localhost:5000/api/queue/skip',
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          Authorization: `Bearer ${token}`
        },
        body: JSON.stringify({
          queueId,
          remarks
        })
      }
    )

    const data = await response.json()

    if (!response.ok) {
      throw new Error(data.message || 'Unable to skip patient.')
    }

    setMessage(`Patient skipped successfully. Queue ID: ${queueId}`)

    setSkipReasons((previous) => ({
      ...previous,
      [queueId]: ''
    }))

    await fetchQueue()

  } catch (err) {
    setError(err.message)
  } finally {
    setSkippingQueueId(null)
  }
}




  const formatDate = (date) => {
    return date ? new Date(date).toLocaleString() : '—'
  }

  if (loading) {
    return <div className="page-content">Loading queue...</div>
  }

  return (
    <div className="page-content">
      <div className="page-heading">
        <div>
          <h2>Queue Management</h2>
          <p>Monitor and manage patient queue records.</p>
        </div>

        <div className="appointment-count">
          {queue.length} records
        </div>
      </div>

      {user?.roleId === 2 && (
        <div className="content-card">
          <h3>Check In Patient</h3>
          <p>Enter the patient's confirmed appointment ID.</p>

          <form className="queue-action-form" onSubmit={handleCheckIn}>
            <input
              type="number"
              min="1"
              placeholder="Enter appointment ID"
              value={appointmentId}
              onChange={(e) => setAppointmentId(e.target.value)}
              required
            />

            <button
              type="submit"
              className="queue-primary-button"
              disabled={submitting}
            >
              {submitting ? 'Checking in...' : 'Check In Patient'}
            </button>
          </form>
        </div>
      )}

      {user?.roleId === 3 && (
        <div className="content-card">
          <h3>Doctor Queue Actions</h3>
          <p>Call the next waiting patient in your department.</p>

          <button className="queue-primary-button" onClick={handleCallNext} disabled={calling}>
            {calling ? 'Calling...' : 'Call Next Patient'}
          </button>
        </div>
      )}


      {message && (
        <div className="queue-feedback queue-success">
          <span>✓</span>
          {message}
        </div>
      )}

      {error && (
        <div className="queue-feedback queue-error">
          <span>!</span>
          {error}
        </div>
      )}

      <div className="content-card">
        <h3>Patient Queue</h3>

        <div className="table-container">
          <table className="appointments-table queue-table">
            <thead>
              <tr>
                <th>Queue ID</th>
                <th>Queue Number</th>
                <th>Patient</th>
                <th>Service</th>
                <th>Check-in Time</th>
                <th>Status</th>
                <th>Actions</th>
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
                    <span className={`status-badge status-${ticket.QUEUE_STATUS?.toLowerCase().replace(/\s+/g, '-')}`}>
                      {ticket.QUEUE_STATUS}
                    </span>
                  </td>
                  
                  <td>
                    {Number(user?.roleId) === 3 &&
                      String(ticket.QUEUE_STATUS).trim().toUpperCase() === 'CALLED' && (
                        <button
                          onClick={() => handleStartService(ticket.QUEUE_ID)}
                          disabled={starting || completing}
                          className='queue-start-button'
                        >
                          {starting ? 'Starting...' : 'Start Service'}
                        </button>
                      )}

                    {Number(user?.roleId) === 3 &&
                      String(ticket.QUEUE_STATUS).trim().toUpperCase() === 'IN SERVICE' && (
                        <button
                          onClick={() => handleCompleteService(ticket.QUEUE_ID)}
                          disabled={completing || starting}
                          className='queue-complete-button'
                        >
                          {completing ? 'Completing...' : 'Complete Service'}
                        </button>
                      )}
                      {[2, 3].includes(Number(user?.roleId)) &&
                        ['WAITING', 'CALLED'].includes(
                          String(ticket.QUEUE_STATUS).trim().toUpperCase()
                        ) &&
                        (
                          Number(user?.roleId) === 2 ||
                          Number(ticket.ASSIGNED_DOCTOR_ID) === Number(user?.staffId)
                        ) && (
                          <div>
                            <input
                              className="skip-reason-input"
                              type="text"
                              placeholder="Reason for skipping"
                              value={skipReasons[ticket.QUEUE_ID] || ''}
                              onChange={(e) =>
                                setSkipReasons((previous) => ({
                                  ...previous,
                                  [ticket.QUEUE_ID]: e.target.value
                                }))
                              }
                            />

                            <button
                              className='queue-skip-button'
                              onClick={() => handleSkipPatient(ticket.QUEUE_ID)}
                              disabled={skippingQueueId !== null}
                            >
                              {skippingQueueId === ticket.QUEUE_ID
                                ? 'Skipping...'
                                : 'Skip Patient'}
                            </button>
                          </div>
                      )}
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


import { useEffect, useState } from 'react'
import { useAuth } from '../context/AuthContext'

function Appointments() {
  const [appointments, setAppointments] = useState([])
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const { token } = useAuth()

  useEffect(() => {
    const fetchAppointments = async () => {
      try {
        const response = await fetch('http://localhost:5000/api/appointments', {
          headers: {
            Authorization: `Bearer ${token}`
          }
        })

        if (!response.ok) {
          throw new Error('Failed to retrieve appointments')
        }

        const data = await response.json()
        setAppointments(data.appointments)
      } catch (err) {
        setError(err.message)
      } finally {
        setLoading(false)
      }
    }

    fetchAppointments()
  }, [token])

  const formatDate = (date) => {
    return new Date(date).toLocaleString()
  }

  if (loading) {
    return <div className="page-content">Loading appointments...</div>
  }

  if (error) {
    return <div className="page-content error-message">{error}</div>
  }

  return (
    <div className="page-content">
      <div className="page-heading">
        <div>
          <h2>Appointments</h2>
          <p>Appointments retrieved from the Oracle database.</p>
        </div>

        <div className="appointment-count">
          {appointments.length} records
        </div>
      </div>

      <div className="content-card">
        <div className="table-container">
          <table className="appointments-table">
            <thead>
              <tr>
                <th>ID</th>
                <th>Patient</th>
                <th>Service</th>
                <th>Appointment Date</th>
                <th>Status</th>
              </tr>
            </thead>

            <tbody>
              {appointments.map((appointment) => (
                <tr key={appointment.APPOINTMENT_ID}>
                  <td>{appointment.APPOINTMENT_ID}</td>

                  <td>
                    {appointment.PATIENT_FIRST_NAME}{' '}
                    {appointment.PATIENT_LAST_NAME}
                  </td>

                  <td>{appointment.SERVICE_NAME || 'Not assigned'}</td>

                  <td>{formatDate(appointment.APPOINTMENT_DATE)}</td>

                  <td>
                    <span
                      className={`status-badge ${appointment.APPOINTMENT_STATUS
                        ?.toLowerCase()
                        .replace(/\s+/g, '-')}`}
                    >
                      {appointment.APPOINTMENT_STATUS}
                    </span>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>

          {appointments.length === 0 && (
            <p className="empty-message">No appointments found.</p>
          )}
        </div>
      </div>
    </div>
  )
}

export default Appointments


import { useEffect, useState } from 'react'
import { useAuth } from '../context/AuthContext'

const API_URL = 'http://localhost:5000/api'

function Appointments() {
  const { token, user } = useAuth()

  const [appointments, setAppointments] = useState([])
  const [departments, setDepartments] = useState([])
  const [patients, setPatients] = useState([])
  const [doctors, setDoctors] = useState([])
  const [services, setServices] = useState([])

  const [loading, setLoading] = useState(true)
  const [error, setError] = useState('')
  const [message, setMessage] = useState('')
  const [submitting, setSubmitting] = useState(false)
  const [confirmingId, setConfirmingId] = useState(null)
  const [cancellingId, setCancellingId] = useState(null)

  const [patientSearch, setPatientSearch] = useState('')
  const [patientId, setPatientId] = useState('')
  const [departmentId, setDepartmentId] = useState('')
  const [doctorId, setDoctorId] = useState('')
  const [serviceId, setServiceId] = useState('')
  const [appointmentDate, setAppointmentDate] = useState('')

  const isReceptionist = Number(user?.roleId) === 2

  const headers = {
    Authorization: `Bearer ${token}`
  }

  // Load appointments
  const fetchAppointments = async () => {
    try {
      const response = await fetch(`${API_URL}/appointments`, {
        headers
      })

      const data = await response.json()

      if (!response.ok) {
        throw new Error(data.message || 'Failed to retrieve appointments.')
      }

      setAppointments(data.appointments || [])
      setError('')
    } catch (err) {
      setError(err.message)
    } finally {
      setLoading(false)
    }
  }

  // Load departments
  useEffect(() => {
    fetchAppointments()

    const fetchDepartments = async () => {
      try {
        const response = await fetch(
          `${API_URL}/appointments/departments`,
          { headers }
        )

        const data = await response.json()

        if (!response.ok) {
          throw new Error(data.message || 'Could not retrieve departments.')
        }

        setDepartments(data.departments || [])
      } catch (err) {
        setError(err.message)
      }
    }

    fetchDepartments()
  }, [token])

  // Search patients
  useEffect(() => {
    const fetchPatients = async () => {
      try {
        const response = await fetch(
          `${API_URL}/appointments/patients?search=${encodeURIComponent(patientSearch)}`,
          { headers }
        )

        const data = await response.json()

        if (!response.ok) {
          throw new Error(data.message || 'Could not retrieve patients.')
        }

        setPatients(data.patients || [])
      } catch (err) {
        setError(err.message)
      }
    }

    if (isReceptionist) {
      fetchPatients()
    }
  }, [patientSearch, token, isReceptionist])

  // Load doctors and services when department changes
  useEffect(() => {
    setDoctors([])
    setServices([])
    setDoctorId('')
    setServiceId('')

    if (!departmentId) return

    const fetchDepartmentOptions = async () => {
      try {
        const [doctorResponse, serviceResponse] = await Promise.all([
          fetch(`${API_URL}/appointments/doctors/${departmentId}`, { headers }),
          fetch(`${API_URL}/appointments/services/${departmentId}`, { headers })
        ])

        const doctorData = await doctorResponse.json()
        const serviceData = await serviceResponse.json()

        if (!doctorResponse.ok) {
          throw new Error(doctorData.message || 'Could not retrieve doctors.')
        }

        if (!serviceResponse.ok) {
          throw new Error(serviceData.message || 'Could not retrieve services.')
        }

        setDoctors(doctorData.doctors || [])
        setServices(serviceData.services || [])
      } catch (err) {
        setError(err.message)
      }
    }

    fetchDepartmentOptions()
  }, [departmentId, token])

  // Create appointment
  const handleCreateAppointment = async (e) => {
    e.preventDefault()

    setMessage('')
    setError('')

    if (!patientId || !departmentId || !doctorId || !appointmentDate) {
      setError('Please complete all required fields.')
      return
    }

    try {
      setSubmitting(true)

      const response = await fetch(`${API_URL}/appointments`, {
        method: 'POST',
        headers: {
          ...headers,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          patientId,
          doctorId,
          departmentId,
          appointmentDate,
          serviceId: serviceId || null
        })
      })

      const data = await response.json()

      if (!response.ok) {
        throw new Error(data.message || 'Could not create appointment.')
      }

      setMessage(
        `Appointment created successfully! Appointment ID: ${data.appointmentId}`
      )

      setPatientId('')
      setPatientSearch('')
      setDepartmentId('')
      setDoctorId('')
      setServiceId('')
      setAppointmentDate('')

      await fetchAppointments()

    } catch (err) {
      setError(err.message)
    } finally {
      setSubmitting(false)
    }
  }

  // Confirm appointment
  const handleConfirmAppointment = async (appointmentId) => {
    const accepted = window.confirm(
      `Are you sure you want to confirm appointment ${appointmentId}?`
    )

    if (!accepted) return

    setMessage('')
    setError('')

    try {
      setConfirmingId(appointmentId)

      const response = await fetch(
        `${API_URL}/appointments/${appointmentId}/confirm`,
        {
          method: 'POST',
          headers
        }
      )

      const data = await response.json()

      if (!response.ok) {
        throw new Error(data.message || 'Could not confirm appointment.')
      }

      setMessage(
        `Appointment ${appointmentId} confirmed successfully.`
      )

      await fetchAppointments()

    } catch (err) {
      setError(err.message)
    } finally {
      setConfirmingId(null)
    }
  }

  // Cancel appointment
  const handleCancelAppointment = async (appointmentId) => {
    const accepted = window.confirm(
      `Are you sure you want to cancel appointment ${appointmentId}?`
    )

    if (!accepted) return

    setMessage('')
    setError('')

    try {
      setCancellingId(appointmentId)

      const response = await fetch(
        `${API_URL}/appointments/${appointmentId}/cancel`,
        {
          method: 'POST',
          headers
        }
      )

      const data = await response.json()

      if (!response.ok) {
        throw new Error(data.message || 'Could not cancel appointment.')
      }

      setMessage(
        `Appointment ${appointmentId} cancelled successfully.`
      )

      await fetchAppointments()

    } catch (err) {
      setError(err.message)
    } finally {
      setCancellingId(null)
    }
  }

  const formatDate = (date) => {
    return new Date(date).toLocaleString()
  }

  const minimumDateTime = new Date(
    Date.now() - new Date().getTimezoneOffset() * 60000
  ).toISOString().slice(0, 16)

  return (
    <div className="page-content">

      <div className="page-heading">
        <div>
          <h2>Appointments</h2>
          <p>Manage appointments retrieved from the Oracle database.</p>
        </div>

        <div className="appointment-count">
          {appointments.length} records
        </div>
      </div>

      {/* Appointment creation form - Receptionist only */}
      {isReceptionist && (
        <div className="content-card appointment-form-card">
          <div className="appointment-section-heading">
            <h3>Create New Appointment</h3>
            <p>Enter the patient and appointment details below.</p>
          </div>

          <form className="appointment-form" onSubmit={handleCreateAppointment}>
            <div className="appointment-form-group">
              <label>Search Patient</label>
              <input
                type="text"
                value={patientSearch}
                onChange={(e) => {
                  setPatientSearch(e.target.value)
                  setPatientId('')
                }}
                placeholder="Search by patient name or ID"
              />
            </div>

            <div className="appointment-form-group">
              <label>Select Patient *</label>
              <select
                value={patientId}
                onChange={(e) => setPatientId(e.target.value)}
                required
              >
                <option value="">Choose a patient</option>

                {patients.map((patient) => (
                  <option
                    key={patient.PATIENT_ID}
                    value={patient.PATIENT_ID}
                  >
                    {patient.PATIENT_ID} - {patient.FIRST_NAME} {patient.LAST_NAME}
                    {patient.PHONE_NUMBER ? ` (${patient.PHONE_NUMBER})` : ''}
                  </option>
                ))}
              </select>

              {patients.length === 0 && (
                <p className="appointment-form-hint">
                  No matching patients found.
                </p>
              )}
            </div>

            <div className="appointment-form-group">
              <label>Department *</label>
              <select
                value={departmentId}
                onChange={(e) => setDepartmentId(e.target.value)}
                required
              >
                <option value="">Choose department</option>

                {departments.map((department) => (
                  <option
                    key={department.DEPARTMENT_ID}
                    value={department.DEPARTMENT_ID}
                  >
                    {department.DEPARTMENT_NAME}
                  </option>
                ))}
              </select>
            </div>

            <div className="appointment-form-group">
              <label>Doctor *</label>
              <select
                value={doctorId}
                onChange={(e) => setDoctorId(e.target.value)}
                required
                disabled={!departmentId}
              >
                <option value="">Choose doctor</option>

                {doctors.map((doctor) => (
                  <option
                    key={doctor.STAFF_ID}
                    value={doctor.STAFF_ID}
                  >
                    {doctor.FIRST_NAME} {doctor.LAST_NAME}
                  </option>
                ))}
              </select>

              {departmentId && doctors.length === 0 && (
                <p className="appointment-form-hint">
                  No active doctors available in this department.
                </p>
              )}
            </div>

            <div className="appointment-form-group">
              <label>Service</label>
              <select
                value={serviceId}
                onChange={(e) => setServiceId(e.target.value)}
                disabled={!departmentId}
              >
                <option value="">Choose service (optional)</option>

                {services.map((service) => (
                  <option
                    key={service.SERVICE_ID}
                    value={service.SERVICE_ID}
                  >
                    {service.SERVICE_NAME}
                  </option>
                ))}
              </select>
            </div>

            <div className="appointment-form-group">
              <label>Appointment Date and Time *</label>
              <input
                type="datetime-local"
                value={appointmentDate}
                min={minimumDateTime}
                onChange={(e) => setAppointmentDate(e.target.value)}
                required
              />
            </div>

            <div className="appointment-form-actions">
              <button
                type="submit"
                className="appointment-create-button"
                disabled={submitting}
              >
                {submitting ? 'Creating Appointment...' : 'Create Appointment'}
              </button>
            </div>
          </form>
        </div>
      )}

      {message && (
        <div className="success-message">
          {message}
        </div>
      )}

      {error && (
        <div className="error-message">
          {error}
        </div>
      )}

      {/* Appointments table */}
      <div className="content-card">
        <div className="appointment-section-heading">
          <h3>Appointment Records</h3>
          <p>Recent appointments and their current status.</p>
        </div>

        {loading ? (
          <p className="appointment-loading">Loading appointments...</p>
        ) : (
          <div className="table-container">
            <table className="appointments-table">
              <thead>
                <tr>
                  <th>ID</th>
                  <th>Patient</th>
                  <th>Service</th>
                  <th>Appointment Date</th>
                  <th>Status</th>
                  {isReceptionist && <th>Action</th>}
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

                    <td>
                      {appointment.SERVICE_NAME || 'Not assigned'}
                    </td>

                    <td>
                      {formatDate(appointment.APPOINTMENT_DATE)}
                    </td>

                    <td>
                      <span
                        className={`status-badge ${appointment.APPOINTMENT_STATUS
                          ?.toLowerCase()
                          .replace(/\s+/g, '-')}`}
                      >
                        {appointment.APPOINTMENT_STATUS}
                      </span>
                    </td>

                    {isReceptionist && (
                      <td>
                        <div className="appointment-action-buttons">
                          {appointment.APPOINTMENT_STATUS === 'Scheduled' && (
                            <button
                              type="button"
                              className="appointment-confirm-button"
                              onClick={() =>
                                handleConfirmAppointment(appointment.APPOINTMENT_ID)
                              }
                              disabled={confirmingId !== null || cancellingId !== null}
                            >
                              {confirmingId === appointment.APPOINTMENT_ID
                                ? 'Confirming...'
                                : 'Confirm'}
                            </button>
                          )}

                          {['Scheduled', 'Confirmed'].includes(
                            appointment.APPOINTMENT_STATUS
                          ) && (
                            <button
                              type="button"
                              className="appointment-cancel-button"
                              onClick={() =>
                                handleCancelAppointment(appointment.APPOINTMENT_ID)
                              }
                              disabled={confirmingId !== null || cancellingId !== null}
                            >
                              {cancellingId === appointment.APPOINTMENT_ID
                                ? 'Cancelling...'
                                : 'Cancel'}
                            </button>
                          )}

                          {!['Scheduled', 'Confirmed'].includes(
                            appointment.APPOINTMENT_STATUS
                          ) && '—'}
                        </div>
                      </td>
                    )}
                  </tr>
                ))}
              </tbody>
            </table>

            {appointments.length === 0 && (
              <p className="empty-message">No appointments found.</p>
            )}
          </div>
        )}
      </div>
    </div>
  )
}

export default Appointments


const express = require('express')
const router = express.Router()
const oracledb = require('oracledb')

const { authenticateToken } = require('../middleware/authMiddleware')

// GET /api/appointments
router.get('/', authenticateToken, async (req, res) => {
  try {
    const connection = req.oracleConnection

    const result = await connection.execute(
      `SELECT
          a.APPOINTMENT_ID,
          a.APPOINTMENT_DATE,
          a.APPOINTMENT_STATUS,
          p.PATIENT_ID,
          p.FIRST_NAME AS PATIENT_FIRST_NAME,
          p.LAST_NAME AS PATIENT_LAST_NAME,
          s.SERVICE_NAME
       FROM APPOINTMENTS a
       JOIN PATIENTS p ON a.PATIENT_ID = p.PATIENT_ID
       LEFT JOIN SERVICES s ON a.SERVICE_ID = s.SERVICE_ID
       ORDER BY a.APPOINTMENT_DATE DESC
       FETCH FIRST 20 ROWS ONLY`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      total: result.rows.length,
      appointments: result.rows
    })
  } catch (error) {
    console.error('Appointment API error:', error.message)
    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve appointments.'
    })
  }
})

// GET /api/appointments/patients?search=
router.get('/patients', authenticateToken, async (req, res) => {
  try {
    const connection = req.oracleConnection
    const search = (req.query.search || '').trim()

    const result = await connection.execute(
      `SELECT
          PATIENT_ID,
          FIRST_NAME,
          LAST_NAME,
          PHONE_NUMBER
       FROM PATIENTS
       WHERE (:search IS NULL
          OR TO_CHAR(PATIENT_ID) LIKE '%' || :search || '%'
          OR UPPER(FIRST_NAME) LIKE '%' || UPPER(:search) || '%'
          OR UPPER(LAST_NAME) LIKE '%' || UPPER(:search) || '%')
       ORDER BY FIRST_NAME, LAST_NAME
       FETCH FIRST 50 ROWS ONLY`,
      {
        search: {
          val: search || null,
          type: oracledb.STRING
        }
      },
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      patients: result.rows
    })
  } catch (error) {
    console.error('Patient lookup error:', error.message)
    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve patients.'
    })
  }
})

// GET /api/appointments/departments
router.get('/departments', authenticateToken, async (req, res) => {
  try {
    const result = await req.oracleConnection.execute(
      `SELECT DEPARTMENT_ID, DEPARTMENT_NAME
       FROM DEPARTMENTS
       ORDER BY DEPARTMENT_NAME`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      departments: result.rows
    })
  } catch (error) {
    console.error('Department lookup error:', error.message)
    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve departments.'
    })
  }
})

// GET /api/appointments/doctors/:departmentId
router.get('/doctors/:departmentId', authenticateToken, async (req, res) => {
  try {
    const departmentId = Number(req.params.departmentId)

    if (!Number.isInteger(departmentId) || departmentId <= 0) {
      return res.status(400).json({
        status: 'error',
        message: 'Invalid department ID.'
      })
    }

    const result = await req.oracleConnection.execute(
      `SELECT
          STAFF_ID,
          FIRST_NAME,
          LAST_NAME,
          DEPARTMENT_ID
       FROM STAFF
       WHERE DEPARTMENT_ID = :departmentId
         AND JOB_TITLE = 'Doctor'
         AND EMPLOYMENT_STATUS = 'Active'
       ORDER BY FIRST_NAME, LAST_NAME`,
      { departmentId },
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      doctors: result.rows
    })
  } catch (error) {
    console.error('Doctor lookup error:', error.message)
    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve doctors.'
    })
  }
})

// GET /api/appointments/services/:departmentId
router.get('/services/:departmentId', authenticateToken, async (req, res) => {
  try {
    const departmentId = Number(req.params.departmentId)

    if (!Number.isInteger(departmentId) || departmentId <= 0) {
      return res.status(400).json({
        status: 'error',
        message: 'Invalid department ID.'
      })
    }

    const result = await req.oracleConnection.execute(
      `SELECT
          SERVICE_ID,
          SERVICE_NAME,
          ESTIMATED_TIME,
          DEPARTMENT_ID
       FROM SERVICES
       WHERE DEPARTMENT_ID = :departmentId
         AND SERVICE_STATUS = 'ACTIVE'
       ORDER BY SERVICE_NAME`,
      { departmentId },
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      services: result.rows
    })
  } catch (error) {
    console.error('Service lookup error:', error.message)
    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve services.'
    })
  }
})

// POST /api/appointments
router.post('/', authenticateToken, async (req, res) => {
  const connection = req.oracleConnection

  try {
    const {
      patientId,
      doctorId,
      departmentId,
      appointmentDate,
      serviceId
    } = req.body

    if (!patientId || !doctorId || !departmentId || !appointmentDate) {
      return res.status(400).json({
        status: 'error',
        message: 'Patient, doctor, department and appointment date are required.'
      })
    }

    const parsedDate = new Date(appointmentDate)

    if (
      Number.isNaN(parsedDate.getTime()) ||
      parsedDate <= new Date()
    ) {
      return res.status(400).json({
        status: 'error',
        message: 'Appointment date must be in the future.'
      })
    }

    const result = await connection.execute(
      `BEGIN
         APPOINTMENT_PKG.CREATE_APPOINTMENT(
           P_PATIENT_ID       => :patientId,
           P_DOCTOR_ID        => :doctorId,
           P_RECEPTIONIST_ID  => :receptionistId,
           P_DEPARTMENT_ID    => :departmentId,
           P_APPOINTMENT_DATE => :appointmentDate,
           P_SERVICE_ID       => :serviceId,
           P_APPOINTMENT_ID   => :appointmentId
         );
       END;`,
      {
        patientId: {
          val: Number(patientId),
          type: oracledb.NUMBER
        },
        doctorId: {
          val: Number(doctorId),
          type: oracledb.NUMBER
        },
        receptionistId: {
          val: Number(req.user.staffId),
          type: oracledb.NUMBER
        },
        departmentId: {
          val: Number(departmentId),
          type: oracledb.NUMBER
        },
        appointmentDate: {
          val: parsedDate,
          type: oracledb.DB_TYPE_TIMESTAMP
        },
        serviceId: {
          val: serviceId ? Number(serviceId) : null,
          type: oracledb.NUMBER
        },
        appointmentId: {
          dir: oracledb.BIND_OUT,
          type: oracledb.NUMBER
        }
      }
    )

    await connection.commit()

    res.status(201).json({
      status: 'success',
      message: 'Appointment created successfully.',
      appointmentId: result.outBinds.appointmentId
    })
  } catch (error) {
    try {
      await connection.rollback()
    } catch (rollbackError) {
      console.error('Appointment rollback error:', rollbackError.message)
    }

    console.error('Appointment creation error:', error.message)

    if (error.errorNum === 20108) {
      return res.status(401).json({
        status: 'error',
        message: 'Please log in again.'
      })
    }

    if (error.errorNum === 20109) {
      return res.status(403).json({
        status: 'error',
        message: 'Only authorized receptionists can create appointments.'
      })
    }

    if (error.errorNum >= 20301 && error.errorNum <= 20305) {
      return res.status(400).json({
        status: 'error',
        message: error.message
      })
    }

    res.status(500).json({
      status: 'error',
      message: 'Could not create appointment.'
    })
  }
})

// POST /api/appointments/:appointmentId/confirm
router.post('/:appointmentId/confirm', authenticateToken, async (req, res) => {
  const connection = req.oracleConnection

  try {
    const appointmentId = Number(req.params.appointmentId)

    if (!Number.isSafeInteger(appointmentId) || appointmentId <= 0) {
      return res.status(400).json({
        status: 'error',
        message: 'Invalid appointment ID.'
      })
    }

    await connection.execute(
      `BEGIN
         APPOINTMENT_PKG.CONFIRM_APPOINTMENT(
           P_APPOINTMENT_ID  => :appointmentId,
           P_RECEPTIONIST_ID => :receptionistId
         );
       END;`,
      {
        appointmentId: {
          val: appointmentId,
          type: oracledb.NUMBER
        },
        receptionistId: {
          val: Number(req.user.staffId),
          type: oracledb.NUMBER
        }
      }
    )

    await connection.commit()

    res.json({
      status: 'success',
      message: 'Appointment confirmed successfully.',
      appointmentId
    })

  } catch (error) {
    try {
      await connection.rollback()
    } catch (rollbackError) {
      console.error('Confirmation rollback error:', rollbackError.message)
    }

    console.error('Appointment confirmation error:', error.message)

    if (error.errorNum === 20108) {
      return res.status(401).json({
        status: 'error',
        message: 'Please log in again.'
      })
    }

    if (error.errorNum === 20109) {
      return res.status(403).json({
        status: 'error',
        message: 'Only authorized receptionists can confirm appointments.'
      })
    }

    if ([20306, 20307].includes(error.errorNum)) {
      return res.status(400).json({
        status: 'error',
        message: error.message
      })
    }

    res.status(500).json({
      status: 'error',
      message: 'Could not confirm appointment.'
    })
  }
})

// POST /api/appointments/:appointmentId/cancel
router.post('/:appointmentId/cancel', authenticateToken, async (req, res) => {
  const connection = req.oracleConnection
  const appointmentId = Number(req.params.appointmentId)

  try {
    if (!Number.isInteger(appointmentId) || appointmentId <= 0) {
      return res.status(400).json({
        status: 'error',
        message: 'Invalid appointment ID.'
      })
    }

    await connection.execute(
      `BEGIN
         APPOINTMENT_PKG.CANCEL_APPOINTMENT(
           P_APPOINTMENT_ID => :appointmentId,
           P_RECEPTIONIST_ID => :receptionistId
         );
       END;`,
      {
        appointmentId,
        receptionistId: req.user.staffId
      }
    )

    await connection.commit()

    res.json({
      status: 'success',
      message: 'Appointment cancelled successfully.'
    })

  } catch (error) {
    await connection.rollback()

    console.error('Cancel appointment error:', error)

    if (error.errorNum === 20108) {
      return res.status(401).json({
        status: 'error',
        message: 'You must log in again.'
      })
    }

    if (error.errorNum === 20109) {
      return res.status(403).json({
        status: 'error',
        message: 'You are not authorized to cancel appointments.'
      })
    }

    if ([20308, 20309].includes(error.errorNum)) {
      return res.status(400).json({
        status: 'error',
        message: error.message.replace(/^ORA-\d+:\s*/, '')
      })
    }

    res.status(500).json({
      status: 'error',
      message: 'Could not cancel appointment.'
    })
  }
})


module.exports = router

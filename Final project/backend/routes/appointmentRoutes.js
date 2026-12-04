
const express = require('express')
const router = express.Router()
const { getConnection } = require('../db')
const oracledb = require('oracledb')

const { authenticateToken } = require('../middleware/authMiddleware')

// GET /api/appointments
// Retrieve the latest 20 appointments
router.get('/', authenticateToken, async (req, res) => {
  let connection

  try {
    connection = await getConnection()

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
       JOIN PATIENTS p
         ON a.PATIENT_ID = p.PATIENT_ID
       LEFT JOIN SERVICES s
         ON a.SERVICE_ID = s.SERVICE_ID
       ORDER BY a.APPOINTMENT_DATE DESC
       FETCH FIRST 20 ROWS ONLY`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      total: result.rows.length,
      appointments: result.rows,
    })

  } catch (error) {
    console.error('Appointment API error:', error.message)

    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve appointments.',
    })

  } finally {
    if (connection) {
      await connection.close()
    }
  }
})

module.exports = router

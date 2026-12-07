
const express = require('express')
const router = express.Router()
const oracledb = require('oracledb')

const { authenticateToken } = require('../middleware/authMiddleware')

// GET /api/dashboard/stats
router.get('/stats', authenticateToken, async (req, res) => {
  try {
    const connection = req.oracleConnection
    const { roleId, staffId } = req.user

    let appointmentScope = ''
    let queueScope = ''

    const binds = (roleId === 3 || roleId === 4)
    ? { staffId }
    : {}

    // Administrator: system-wide statistics.
    if (roleId === 1) {
      appointmentScope = ''
      queueScope = ''
    }

    // Receptionist: today's hospital-wide activity.
    else if (roleId === 2) {
      appointmentScope = 'AND TRUNC(a.APPOINTMENT_DATE) = TRUNC(SYSDATE)'
      queueScope = ''
    }

    // Doctor: only appointments and queues assigned to this doctor.
    else if (roleId === 3) {
      appointmentScope = `
        AND TRUNC(a.APPOINTMENT_DATE) = TRUNC(SYSDATE)
        AND a.STAFF_ID = :staffId
      `
      queueScope = 'AND a.STAFF_ID = :staffId'
    }

    // Department Manager: only their department.
    else if (roleId === 4) {
      appointmentScope = `
        AND TRUNC(a.APPOINTMENT_DATE) = TRUNC(SYSDATE)
        AND a.DEPARTMENT_ID = (
          SELECT DEPARTMENT_ID
          FROM STAFF
          WHERE STAFF_ID = :staffId
        )
      `
      queueScope = `
        AND a.DEPARTMENT_ID = (
          SELECT DEPARTMENT_ID
          FROM STAFF
          WHERE STAFF_ID = :staffId
        )
      `
    } else {
      return res.status(403).json({
        status: 'error',
        message: 'You are not authorized to view dashboard statistics.'
      })
    }

    let appointmentDateCondition = ''

    if (roleId === 1) {
      appointmentDateCondition = ''
    } else {
      appointmentDateCondition = appointmentScope
    }

    const appointmentResult = await connection.execute(
      `SELECT
          COUNT(*) AS TOTAL_APPOINTMENTS,
          NVL(SUM(CASE
            WHEN UPPER(a.APPOINTMENT_STATUS) = 'CONFIRMED'
            THEN 1 ELSE 0 END), 0) AS CONFIRMED_APPOINTMENTS,
          NVL(SUM(CASE
            WHEN UPPER(a.APPOINTMENT_STATUS) = 'COMPLETED'
            THEN 1 ELSE 0 END), 0) AS COMPLETED_APPOINTMENTS,
          NVL(SUM(CASE
            WHEN UPPER(a.APPOINTMENT_STATUS) = 'CANCELLED'
            THEN 1 ELSE 0 END), 0) AS CANCELLED_APPOINTMENTS
       FROM APPOINTMENTS a
       WHERE 1 = 1
       ${appointmentDateCondition}`,
      binds,
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    const queueResult = await connection.execute(
      `SELECT
          COUNT(CASE
            WHEN UPPER(q.QUEUE_STATUS) = 'WAITING'
            THEN 1 END) AS WAITING_PATIENTS,
          COUNT(CASE
            WHEN UPPER(q.QUEUE_STATUS) = 'CALLED'
            THEN 1 END) AS CALLED_PATIENTS,
          COUNT(CASE
            WHEN UPPER(q.QUEUE_STATUS) = 'IN SERVICE'
            THEN 1 END) AS IN_SERVICE_PATIENTS,
          COUNT(CASE
            WHEN UPPER(q.QUEUE_STATUS) = 'COMPLETED'
            THEN 1 END) AS COMPLETED_SERVICES
       FROM QUEUE_TICKETS q
       JOIN APPOINTMENTS a
         ON a.APPOINTMENT_ID = q.APPOINTMENT_ID
       WHERE q.QUEUE_DATE = TRUNC(SYSDATE)
       ${queueScope}`,
      binds,
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      roleId,
      statistics: {
        ...appointmentResult.rows[0],
        ...queueResult.rows[0]
      }
    })

  } catch (error) {
    console.error('Dashboard API error:', error)

    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve dashboard statistics.'
    })
  }
})

module.exports = router

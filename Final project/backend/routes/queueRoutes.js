
const express = require('express')
const router = express.Router()
const oracledb = require('oracledb')

const { authenticateToken } = require('../middleware/authMiddleware')

// GET /api/queue
router.get('/', authenticateToken, async (req, res) => {
  try {
    // Reuse the authenticated Oracle connection.
    const connection = req.oracleConnection

    const result = await connection.execute(
      `SELECT
          q.QUEUE_ID,
          q.APPOINTMENT_ID,
          q.QUEUE_NUMBER,
          q.QUEUE_DATE,
          q.CHECK_IN_TIME,
          q.CALLED_TIME,
          q.QUEUE_STATUS,
          p.FIRST_NAME AS PATIENT_FIRST_NAME,
          p.LAST_NAME AS PATIENT_LAST_NAME,
          a.STAFF_ID AS ASSIGNED_DOCTOR_ID,
          s.SERVICE_NAME
       FROM QUEUE_TICKETS q
       JOIN APPOINTMENTS a
         ON q.APPOINTMENT_ID = a.APPOINTMENT_ID
       JOIN PATIENTS p
         ON a.PATIENT_ID = p.PATIENT_ID
       LEFT JOIN SERVICES s
         ON q.SERVICE_ID = s.SERVICE_ID
       ORDER BY q.QUEUE_DATE DESC, q.QUEUE_NUMBER
       FETCH FIRST 50 ROWS ONLY`,
      [],
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    res.json({
      status: 'success',
      total: result.rows.length,
      queue: result.rows
    })

  } catch (error) {
    console.error('Queue API error:', error.message)

    res.status(500).json({
      status: 'error',
      message: 'Could not retrieve queue records.'
    })
  }
})


 // POST /api/queue/check-in
router.post('/check-in', authenticateToken, async (req, res) => {
  const { appointmentId } = req.body

  if (!Number.isInteger(Number(appointmentId)) || Number(appointmentId) <= 0) {
    return res.status(400).json({
      status: 'error',
      message: 'A valid appointment ID is required.'
    })
  }

  try {
    const connection = req.oracleConnection

    const result = await connection.execute(
      `BEGIN
         QUEUE_PKG.CHECK_IN_PATIENT(
           P_APPOINTMENT_ID => :appointmentId,
           P_STAFF_ID       => :staffId,
           P_QUEUE_ID       => :queueId,
           P_QUEUE_NUMBER   => :queueNumber
         );
       END;`,
      {
        appointmentId: Number(appointmentId),
        staffId: req.user.staffId,
        queueId: {
          dir: oracledb.BIND_OUT,
          type: oracledb.NUMBER
        },
        queueNumber: {
          dir: oracledb.BIND_OUT,
          type: oracledb.STRING,
          maxSize: 50
        }
      }
    )
    await connection.commit()

    res.json({
      status: 'success',
      message: 'Patient checked in successfully.',
      queueId: result.outBinds.queueId,
      queueNumber: result.outBinds.queueNumber
    })

  } catch (error) {
    console.error('Patient check-in error:', error.message)

    res.status(400).json({
      status: 'error',
      message: error.message
    })
  }
})


router.post('/call-next', authenticateToken, async (req, res) => {
  try {
    const connection = req.oracleConnection

    console.log('Call Next - Doctor ID:', req.user.staffId)

    const result = await connection.execute(
      `BEGIN
         QUEUE_PKG.CALL_NEXT_PATIENT(
           P_DOCTOR_ID => :doctorId,
           P_QUEUE_ID  => :queueId
         );
       END;`,
      {
        doctorId: req.user.staffId,
        queueId: {
          dir: oracledb.BIND_OUT,
          type: oracledb.NUMBER
        }
      }
    )

    const queueId = result.outBinds.queueId

    console.log('Call Next - Returned Queue ID:', queueId)

    if (!queueId) {
      throw new Error('Oracle did not return a queue ID.')
    }

    // Verify the update before committing.
    const check = await connection.execute(
      `SELECT QUEUE_ID, QUEUE_STATUS, CALLED_TIME
       FROM QUEUE_TICKETS
       WHERE QUEUE_ID = :queueId`,
      { queueId },
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    console.log('Call Next - Database verification:', check.rows)

    await connection.commit()

    res.json({
      status: 'success',
      message: 'Next patient called successfully.',
      queueId,
      verification: check.rows[0]
    })

  } catch (error) {
    console.error('Call next patient error:', error)

    try {
      await req.oracleConnection.rollback()
    } catch (rollbackError) {
      console.error('Rollback error:', rollbackError)
    }

    res.status(400).json({
      status: 'error',
      message: error.message
    })
  }
})



router.post('/start-service', authenticateToken, async (req, res) => {
  const { queueId } = req.body

  if (!Number.isInteger(Number(queueId)) || Number(queueId) <= 0) {
    return res.status(400).json({
      status: 'error',
      message: 'A valid queue ID is required.'
    })
  }

  try {
    const connection = req.oracleConnection

    await connection.execute(
      `BEGIN
         QUEUE_PKG.START_SERVICE(
           P_QUEUE_ID => :queueId,
           P_STAFF_ID => :staffId
         );
       END;`,
      {
        queueId: Number(queueId),
        staffId: req.user.staffId
      }
    )

    await connection.commit()

    res.json({
      status: 'success',
      message: 'Service started successfully.',
      queueId: Number(queueId)
    })

  } catch (error) {
    console.error('Start service error:', error.message)

    res.status(400).json({
      status: 'error',
      message: error.message
    })
  }
})


// POST /api/queue/complete-service
router.post('/complete-service', authenticateToken, async (req, res) => {
  const { queueId } = req.body

  // Validate queue ID
  if (!queueId || !Number.isInteger(Number(queueId)) || Number(queueId) <= 0) {
    return res.status(400).json({
      status: 'error',
      message: 'A valid queue ID is required.'
    })
  }

  try {
    const connection = req.oracleConnection

    await connection.execute(
      `BEGIN
         QUEUE_PKG.COMPLETE_SERVICE(
           P_QUEUE_ID => :queueId,
           P_STAFF_ID => :staffId
         );
       END;`,
      {
        queueId: Number(queueId),
        staffId: req.user.staffId
      }
    )

    await connection.commit()

    res.json({
      status: 'success',
      message: 'Service completed successfully.',
      queueId: Number(queueId)
    })

  } catch (error) {
    console.error('Complete service error:', error)

    try {
      await req.oracleConnection.rollback()
    } catch (rollbackError) {
      console.error('Rollback error:', rollbackError)
    }

    res.status(400).json({
      status: 'error',
      message: error.message
    })
  }
})


router.post('/skip', authenticateToken, async (req, res) => {
  const { queueId, remarks } = req.body

  if (!queueId || !Number.isInteger(Number(queueId)) || Number(queueId) <= 0) {
    return res.status(400).json({
      status: 'error',
      message: 'A valid queue ID is required.'
    })
  }

  if (!remarks || !remarks.trim()) {
    return res.status(400).json({
      status: 'error',
      message: 'Please provide a reason for skipping this patient.'
    })
  }

  try {
    const connection = req.oracleConnection

    await connection.execute(
      `BEGIN
         QUEUE_PKG.SKIP_PATIENT(
           P_QUEUE_ID => :queueId,
           P_STAFF_ID => :staffId,
           P_REMARKS  => :remarks
         );
       END;`,
      {
        queueId: Number(queueId),
        staffId: req.user.staffId,
        remarks: remarks.trim()
      }
    )
    
    await connection.commit()

    res.json({
      status: 'success',
      message: 'Patient skipped successfully.',
      queueId: Number(queueId)
    })

  } catch (error) {
    console.error('Skip patient error:', error)

    try {
      await req.oracleConnection.rollback()
    } catch (rollbackError) {
      console.error('Rollback error:', rollbackError)
    }

    res.status(400).json({
      status: 'error',
      message: error.message
    })
  }
})







module.exports = router

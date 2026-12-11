
const express = require('express')
const oracledb = require('oracledb')
const router = express.Router()

const { authenticateToken } = require('../middleware/authMiddleware')

const ROLE_NAMES = {
  1: 'Administrator',
  2: 'Receptionist',
  3: 'Doctor',
  4: 'Department Manager'
}

// POST /api/ai-assistant/chat
router.post('/chat', authenticateToken, async (req, res) => {
  try {
    const { message } = req.body
    const { roleId, staffId } = req.user
    const connection = req.oracleConnection

    if (typeof message !== 'string' || !message.trim()) {
      return res.status(400).json({
        status: 'error',
        message: 'Please enter a question.'
      })
    }

    if (message.length > 1000) {
      return res.status(400).json({
        status: 'error',
        message: 'Your question must not exceed 1000 characters.'
      })
    }

    if (!ROLE_NAMES[roleId]) {
      return res.status(403).json({
        status: 'error',
        message: 'Your role is not authorized to use the AI Assistant.'
      })
    }

    // Apply the same data scope used by the DQMS dashboard.
    let appointmentScope = ''
    let queueScope = ''
    const binds = {}

    if (roleId === 2) {
      // Receptionist: today's hospital-wide activity.
      appointmentScope = `
        AND TRUNC(a.APPOINTMENT_DATE) = TRUNC(SYSDATE)
      `
    } else if (roleId === 3) {
      // Doctor: today's appointments assigned to this doctor.
      appointmentScope = `
        AND TRUNC(a.APPOINTMENT_DATE) = TRUNC(SYSDATE)
        AND a.STAFF_ID = :staffId
      `
      queueScope = `AND a.STAFF_ID = :staffId`
      binds.staffId = staffId
    } else if (roleId === 4) {
      // Manager: today's activity in their department.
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
      binds.staffId = staffId
    }

    // Retrieve only aggregate appointment statistics.
    const appointmentResult = await connection.execute(
      `SELECT
          COUNT(*) AS TOTAL_APPOINTMENTS,
          NVL(SUM(CASE
            WHEN UPPER(a.APPOINTMENT_STATUS) = 'SCHEDULED'
            THEN 1 ELSE 0 END), 0) AS SCHEDULED_APPOINTMENTS,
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
       ${appointmentScope}`,
      binds,
      { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )

    // Retrieve only aggregate queue statistics.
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



    const departmentPerformanceResult = await connection.execute(
    `WITH EVENT_TIMES AS (
        SELECT
        QUEUE_ID,
        MIN(CASE WHEN ACTION_TYPE = 'CHECKED_IN'
            THEN ACTION_TIME END) AS CHECKED_IN,
        MIN(CASE WHEN ACTION_TYPE = 'CALLED'
            THEN ACTION_TIME END) AS CALLED,
        MIN(CASE WHEN ACTION_TYPE = 'SERVICE_STARTED'
            THEN ACTION_TIME END) AS SERVICE_STARTED,
        MIN(CASE WHEN ACTION_TYPE = 'SERVICE_COMPLETED'
            THEN ACTION_TIME END) AS SERVICE_COMPLETED
        FROM QUEUE_HISTORY
        GROUP BY QUEUE_ID
    )
    SELECT
        MAX(q.QUEUE_DATE) AS PERFORMANCE_DATE,
        d.DEPARTMENT_NAME,
        COUNT(q.QUEUE_ID) AS TOTAL_TICKETS,
        COUNT(CASE WHEN UPPER(q.QUEUE_STATUS) = 'WAITING'
            THEN 1 END) AS WAITING,
        COUNT(CASE WHEN UPPER(q.QUEUE_STATUS) = 'CALLED'
            THEN 1 END) AS CALLED,
        COUNT(CASE WHEN UPPER(q.QUEUE_STATUS) = 'COMPLETED'
            THEN 1 END) AS COMPLETED,
        COUNT(CASE WHEN UPPER(q.QUEUE_STATUS) = 'SKIPPED'
            THEN 1 END) AS SKIPPED,
        
        NVL(ROUND(AVG(
        CASE WHEN e.SERVICE_STARTED IS NOT NULL
                AND e.SERVICE_COMPLETED IS NOT NULL
            THEN (CAST(e.SERVICE_COMPLETED AS DATE) -
                CAST(e.SERVICE_STARTED AS DATE)) * 1440
        END
        ), 2), 0) AS AVG_SERVICE_MINUTES, 
        ROUND(AVG(
            CASE
                WHEN e.CHECKED_IN IS NOT NULL
                AND e.CALLED IS NOT NULL
                THEN (CAST(e.CALLED AS DATE) -
                    CAST(e.CHECKED_IN AS DATE)) * 1440
            END
        ), 2) AS AVG_WAITING_MINUTES
    FROM QUEUE_TICKETS q
    JOIN APPOINTMENTS a
        ON a.APPOINTMENT_ID = q.APPOINTMENT_ID
    JOIN DEPARTMENTS d
        ON d.DEPARTMENT_ID = a.DEPARTMENT_ID
    LEFT JOIN EVENT_TIMES e
        ON e.QUEUE_ID = q.QUEUE_ID
    WHERE q.QUEUE_DATE = (
        SELECT MAX(q2.QUEUE_DATE)
        FROM QUEUE_TICKETS q2
        JOIN APPOINTMENTS a2
            ON a2.APPOINTMENT_ID = q2.APPOINTMENT_ID
        WHERE a2.DEPARTMENT_ID = a.DEPARTMENT_ID
    )
    ${queueScope}
    GROUP BY d.DEPARTMENT_ID, d.DEPARTMENT_NAME
    ORDER BY d.DEPARTMENT_NAME`,
    binds,
    { outFormat: oracledb.OUT_FORMAT_OBJECT }
    )
    const performanceDate =
    departmentPerformanceResult.rows.length > 0
        ? new Date(
            departmentPerformanceResult.rows[0].PERFORMANCE_DATE
          ).toLocaleDateString('en-GB', {
            day: '2-digit',
            month: 'long',
            year: 'numeric',
            timeZone: 'Africa/Kigali'
          })
        : null

        const departmentTotalsResult = await connection.execute(
            `SELECT
                d.DEPARTMENT_ID,
                d.DEPARTMENT_NAME,
                COUNT(q.QUEUE_ID) AS TOTAL_TICKETS
            FROM DEPARTMENTS d
            LEFT JOIN APPOINTMENTS a
                ON a.DEPARTMENT_ID = d.DEPARTMENT_ID
            LEFT JOIN QUEUE_TICKETS q
                ON q.APPOINTMENT_ID = a.APPOINTMENT_ID
            WHERE 1 = 1
            ${roleId === 4 ? `
                AND d.DEPARTMENT_ID = (
                    SELECT DEPARTMENT_ID
                    FROM STAFF
                    WHERE STAFF_ID = :staffId
                )
            ` : ''}
            GROUP BY d.DEPARTMENT_ID, d.DEPARTMENT_NAME
            ORDER BY TOTAL_TICKETS DESC`,
            binds,
            { outFormat: oracledb.OUT_FORMAT_OBJECT }
        )

    
        const doctorPerformanceResult = await connection.execute(
            `WITH EVENT_TIMES AS (
                SELECT
                    QUEUE_ID,
                    MIN(CASE WHEN ACTION_TYPE = 'CHECKED_IN'
                        THEN ACTION_TIME END) AS CHECKED_IN,
                    MIN(CASE WHEN ACTION_TYPE = 'CALLED'
                        THEN ACTION_TIME END) AS CALLED,
                    MIN(CASE WHEN ACTION_TYPE = 'SERVICE_STARTED'
                        THEN ACTION_TIME END) AS SERVICE_STARTED,
                    MIN(CASE WHEN ACTION_TYPE = 'SERVICE_COMPLETED'
                        THEN ACTION_TIME END) AS SERVICE_COMPLETED
                FROM QUEUE_HISTORY
                GROUP BY QUEUE_ID
            )
            SELECT
                s.STAFF_ID,
                s.FIRST_NAME || ' ' || s.LAST_NAME AS DOCTOR_NAME,
                d.DEPARTMENT_NAME,
                COUNT(q.QUEUE_ID) AS TOTAL_TICKETS,
                COUNT(CASE WHEN UPPER(q.QUEUE_STATUS) = 'WAITING'
                    THEN 1 END) AS WAITING,
                COUNT(CASE WHEN UPPER(q.QUEUE_STATUS) = 'COMPLETED'
                    THEN 1 END) AS COMPLETED,
                ROUND(AVG(
                    CASE
                        WHEN e.CHECKED_IN IS NOT NULL
                        AND e.CALLED IS NOT NULL
                        THEN (CAST(e.CALLED AS DATE) -
                            CAST(e.CHECKED_IN AS DATE)) * 1440
                    END
                ), 2) AS AVG_WAITING_MINUTES,
                NVL(ROUND(AVG(
                    CASE WHEN e.SERVICE_STARTED IS NOT NULL
                        AND e.SERVICE_COMPLETED IS NOT NULL
                    THEN (CAST(e.SERVICE_COMPLETED AS DATE) -
                        CAST(e.SERVICE_STARTED AS DATE)) * 1440
                    END
                ), 2), 0) AS AVG_SERVICE_MINUTES
            FROM STAFF s
            JOIN APPOINTMENTS a
                ON a.STAFF_ID = s.STAFF_ID
            JOIN QUEUE_TICKETS q
                ON q.APPOINTMENT_ID = a.APPOINTMENT_ID
            JOIN DEPARTMENTS d
                ON d.DEPARTMENT_ID = s.DEPARTMENT_ID
            LEFT JOIN EVENT_TIMES e
                ON e.QUEUE_ID = q.QUEUE_ID
            WHERE UPPER(s.JOB_TITLE) LIKE '%DOCTOR%'
            AND q.QUEUE_DATE = (
                SELECT MAX(QUEUE_DATE)
                FROM QUEUE_TICKETS
            )
            ${queueScope}
            GROUP BY
                s.STAFF_ID,
                s.FIRST_NAME,
                s.LAST_NAME,
                d.DEPARTMENT_NAME
            ORDER BY AVG_WAITING_MINUTES DESC`,
            binds,
            { outFormat: oracledb.OUT_FORMAT_OBJECT }
        )

        console.log('Logged-in role:', roleId)
        console.log('Logged-in staff ID:', staffId)
        console.log('Queue scope:', queueScope)
        console.log('Doctor performance:', doctorPerformanceResult.rows)
            

    const statistics = {
        appointments: appointmentResult.rows[0],
        queue: queueResult.rows[0],
        departmentPerformance: departmentPerformanceResult.rows,
        performanceDate: performanceDate,
        departmentTotals: departmentTotalsResult.rows,
        doctorPerformance: doctorPerformanceResult.rows
    }
    console.log(
        'ALL-TIME DEPARTMENT TOTALS:',
        JSON.stringify(statistics.departmentTotals, null, 2)
    )
    console.log(
        'Statistics sent to Ollama:',
        JSON.stringify(statistics, null, 2)
    )


    const roleName = ROLE_NAMES[roleId]

    // Ask the local Ollama model to explain the retrieved statistics.
    const ollamaResponse = await fetch(
      'http://localhost:11434/api/chat',
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          model: 'qwen2.5:3b',
          stream: false,
          messages: [
            {
              role: 'system',
              content: `
You are the DQMS (Digital Queue Management System) AI Assistant.

The logged-in user has the role: ${roleName}.

Answer questions using only the DQMS statistics supplied below.

Explain the numbers clearly and briefly.

IMPORTANT DATE RULES:
- Appointment and queue statistics retain their original date scope.
- Department performance represents the latest available queue date, not necessarily today.
- Use performanceDate to identify the date of department performance.
- When discussing department performance, explicitly mention its date.
- Never describe historical department performance as today's performance.
- If performanceDate is null or departmentPerformance is empty, explain that no department performance data is available.
- Do not invent statistics or patient information.
- If the supplied statistics do not answer a question, say so.
- Do not generate SQL or claim to have changed database records.
- These statistics are the user's authorized data.
- Never say department performance data is unavailable when departmentPerformance contains records.
- Only say performance data is unavailable when departmentPerformance is empty or performanceDate is null.
- Do not repeat the performance date unnecessarily.
- Present the performance date in a readable format.
DOCTOR PERFORMANCE RULES:
- Doctor performance data is provided in doctorPerformance.
- Use doctorPerformance when answering questions about doctors.
- Do not use departmentPerformance as a substitute for doctorPerformance.
- Each record represents one doctor's performance.
- Use DOCTOR_NAME to identify the doctor.
- Use AVG_WAITING_MINUTES when comparing average waiting times.
- Use AVG_SERVICE_MINUTES when comparing average service times.
- Use TOTAL_TICKETS, WAITING, and COMPLETED for ticket statistics.
- The doctorPerformance records use the latest available queue date identified by performanceDate.
- If doctorPerformance contains records, never claim that doctor performance data is unavailable.
- If multiple doctors have equal average waiting times, explain that they are tied.
- Do not claim a doctor has the highest waiting time when the available values are equal.
- A value of 0 minutes is a valid calculated or reported value.
- Do not interpret an average waiting time of 0 as missing data.
- If only one doctor is available, identify that doctor as the only doctor in the available records.
- If all doctors have an average waiting time of 0, explain that they are tied at 0 minutes.
- Distinguish between zero minutes and unavailable data.
- If AVG_WAITING_MINUTES is null, say that the average waiting time cannot yet be calculated.
- Never describe null as 0 minutes.
- Only report 0 minutes when the database contains a measured average of zero.
- Identify doctors by name and department when those details are available.
- Never expose database column names, SQL terms, or internal implementation details.
- Never mention AVG_WAITING_MINUTES to users.
- When AVG_WAITING_MINUTES is null, explain in simple language that the average waiting time cannot yet be calculated because there are no completed check-in-to-call records.
- Use the doctor's name and department when available.
- Keep answers friendly, clear, and concise.
ALL-TIME DEPARTMENT TOTAL RULES:
- Use departmentTotals for questions about total tickets by department.
- Use departmentTotals to identify the department with the highest all-time ticket count.
- Do not use departmentPerformance for all-time department rankings.
- departmentPerformance contains statistics for the latest available queue date for each department.
- Respect the user's authorized department scope.
- Do not confuse all-time ticket totals with latest-date ticket totals.
- When asked which doctor has the highest average waiting time,
  compare AVG_WAITING_MINUTES in doctorPerformance.
- Identify the doctor using DOCTOR_NAME, not just the department.
- Include the doctor's department and average waiting time.
- Ignore doctors whose AVG_WAITING_MINUTES is null.
- If multiple doctors have the same highest average, identify all of them.
IMPORTANT REPORTING RULES:

1. For questions about the department with the most queue tickets,
   ALWAYS use the departmentTotals array.

2. departmentTotals contains ALL-TIME ticket counts for each department.

3. Compare the TOTAL_TICKETS values in departmentTotals and identify
   the department with the largest value.

4. NEVER use departmentPerformance to answer questions about
   all-time department ticket totals or rankings.

5. departmentPerformance contains only the latest available
   queue performance for each department.

6. For hospital-wide total queue tickets, calculate the sum of
   TOTAL_TICKETS in departmentTotals.

7. Do not confuse doctorPerformance, departmentPerformance,
   and departmentTotals.

8. When departmentTotals is provided, never claim that department
   totals are unavailable.

DQMS statistics:
${JSON.stringify(statistics, null, 2)}
              `
            },
            {
              role: 'user',
              content: message.trim()
            }
          ],
          options: {
            temperature: 0.2
          }
        }),
        signal: AbortSignal.timeout(60000)
      }
    )

    if (!ollamaResponse.ok) {
      throw new Error(`Ollama returned HTTP ${ollamaResponse.status}`)
    }

    const aiResult = await ollamaResponse.json()

    res.json({
      status: 'success',
      answer: aiResult.message?.content || 'I could not generate an answer.',
      role: roleName,
      statistics
    })

  } catch (error) {
    console.error('DQMS AI Assistant error:', error)

    res.status(500).json({
      status: 'error',
      message: 'The AI Assistant could not process your question. Check that Ollama is running and try again.'
    })
  }
})

module.exports = router

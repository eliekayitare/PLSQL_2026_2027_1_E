const { sessions } = require('../authSession')

function authenticateToken(req, res, next) {
  const authHeader = req.headers.authorization

  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return res.status(401).json({
      status: 'error',
      message: 'Authentication required. Please log in.'
    })
  }

  const token = authHeader.split(' ')[1]
  const session = sessions.get(token)

  if (!session) {
    return res.status(401).json({
      status: 'error',
      message: 'Invalid or expired session. Please log in again.'
    })
  }

  req.user = {
    username: session.username,
    staffId: session.staffId,
    roleId: session.roleId
  }

  req.oracleConnection = session.connection

  next()
}

module.exports = { authenticateToken }
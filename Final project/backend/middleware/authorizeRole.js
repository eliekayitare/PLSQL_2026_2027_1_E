function authorizeRoles(...allowedRoleIds) {
  return (req, res, next) => {
    if (!req.user) {
      return res.status(401).json({
        status: 'error',
        message: 'Please log in first.'
      })
    }

    if (!allowedRoleIds.includes(req.user.roleId)) {
      return res.status(403).json({
        status: 'error',
        message: 'Access denied. Your role is not authorized.'
      })
    }

    next()
  }
}

module.exports = { authorizeRoles }
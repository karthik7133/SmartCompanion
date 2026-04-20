const roleCheck = (allowedRoles) => {
    return (req, res, next) => {
        if (!req.dbUser) {
            return res.status(401).json({ message: 'User not found in DB' });
        }
        
        if (!allowedRoles.includes(req.dbUser.role)) {
            return res.status(403).json({ message: 'Forbidden: Insufficient privileges' });
        }
        
        next();
    };
};

module.exports = { roleCheck };

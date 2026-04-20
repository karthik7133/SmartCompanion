const crypto = require('crypto');

const generateInviteCode = () => {
    // Generates a random string, typically used 'ELD' prefix + 5 chars
    const base = crypto.randomBytes(3).toString('hex').toUpperCase();
    return `ELD${base.substring(0, 5)}`;
};

module.exports = generateInviteCode;

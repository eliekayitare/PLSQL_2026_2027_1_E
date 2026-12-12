const { parsePhoneNumberFromString } = require('libphonenumber-js/max');

const DEMO_PHONE_PREFIX = 'DEMO-PHONE-NOT-ASSIGNED';
const placeholderPattern = /^DEMO-PHONE-NOT-ASSIGNED-([A-Z]{2})-(\d+)$/;

function createUnassignedDemoPhone(countryCode, customerId) {
  const iso = String(countryCode || '').trim().toUpperCase();
  const id = String(customerId ?? '').trim();
  if (!/^[A-Z]{2}$/.test(iso) || !/^\d+$/.test(id)) throw new Error('A country ISO code and customer ID are required for a demonstration placeholder.');
  return `${DEMO_PHONE_PREFIX}-${iso}-${id}`;
}

function normalizeCustomerPhone(value, countryCode, options = {}) {
  const text = String(value || '').trim();
  if (!text) return { phone: null, isDemoPlaceholder: false };
  const marker = text.match(placeholderPattern);
  if (marker) {
    const sameCountry = marker[1] === String(countryCode || '').trim().toUpperCase();
    const sameCustomer = String(options.customerId ?? '') === marker[2];
    if (options.allowExistingDemoPlaceholder && sameCountry && sameCustomer) return { phone: text, isDemoPlaceholder: true };
    throw new Error('Demonstration placeholders can only be retained on their existing customer record and country.');
  }
  const parsed = parsePhoneNumberFromString(text, countryCode);
  if (!parsed || !parsed.isValid() || (countryCode && parsed.country && parsed.country !== countryCode)) throw new Error('Enter a valid phone number for the selected country.');
  return { phone: parsed.format('E.164'), isDemoPlaceholder: false };
}

module.exports = { DEMO_PHONE_PREFIX, createUnassignedDemoPhone, normalizeCustomerPhone };

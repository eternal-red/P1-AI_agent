export function formatPhoneNumber(phoneNumber) {
  // Strip all non-digit characters except + sign
  let digitsOnly = phoneNumber.replace(/[^\d+]/g, '');
  
  // If number already has a + prefix, return it as is
  if (digitsOnly.startsWith('+')) {
    return digitsOnly;
  }
  
  // Add +1 (North American) country code if needed
  if (digitsOnly.length === 10) {
    return `+1${digitsOnly}`;
  }
  
  // If number already has country code without +, add the +
  if (digitsOnly.length === 11 && digitsOnly.startsWith('1')) {
    return `+${digitsOnly}`;
  }
  
  // Return original if we can't determine the format
  return `+${digitsOnly}`;
}
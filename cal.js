const API_KEY = 'cal_live_570469a8c447c242f739e82abf701ec5'; // api for yuriishida cal.com
const USERNAME = 'yuri-xu10593';
const SLUG = '30min';
const TIMEZONE = 'America/New_York';

/**
 * Get available times from Cal.com
 */
function getAvailableTimes(startDate, endDate, duration = 30) {
  const url = `https://api.cal.com/v2/slots?eventTypeSlug=${SLUG}&username=${USERNAME}&start=${startDate}&end=${endDate}&timeZone=${TIMEZONE}&duration=${duration}`;

  const options = {
    method: 'GET',
    headers: {
      'cal-api-version': '2024-09-04',
      'Authorization': `Bearer ${API_KEY}`
    }
  }; 

  return fetch(url, options)
    .then(res => res.json())
    .then(data => {
      console.dir(data, { depth: null });
      return data;
    })
    .catch(err => console.error('Error fetching times:', err));
}

/**
 * Book a time on Cal.com
 */
function bookTime(startTime, attendee, location) {
  const url = `https://api.cal.com/v2/bookings`;

  const options = {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'cal-api-version': '2024-08-13',
      'Authorization': `Bearer ${API_KEY}`
    },
    body: JSON.stringify({
      start: startTime,
      attendee,
      username: USERNAME,
      eventTypeSlug: SLUG,
      location
    })
  };

  return fetch(url, options)
    .then(res => res.json())
    .then(data => {
      console.dir(data, { depth: null });
      return data;
    })
    .catch(err => console.error('Error booking time:', err));
}

// Example usage:
//getAvailableTimes('2025-07-15', '2025-07-22');

const attendee = {
  name: "Sam Brown",
  timeZone: TIMEZONE,
  email: "xupeter189@gmail.com",
  phoneNumber: "+16155732530"
};

const location_call = {
  type: "phone"
};

//bookTime('2025-07-22T16:00:00.000-04:00', attendee, location_call);
//bookTime('2025-07-30T15:00:00.000Z',attendee,location_call);
export { getAvailableTimes, bookTime };

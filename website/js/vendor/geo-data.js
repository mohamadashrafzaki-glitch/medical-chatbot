// Geographic lookup data for profile country/city selectors.
// Loaded as a plain script before dashboard JS files.
const GEO_DATA = {
  'Algeria': ['Algiers','Oran','Constantine','Annaba','Blida','Batna'],
  'Argentina': ['Buenos Aires','Córdoba','Rosario','Mendoza','La Plata'],
  'Australia': ['Sydney','Melbourne','Brisbane','Perth','Adelaide','Canberra'],
  'Brazil': ['São Paulo','Rio de Janeiro','Brasília','Salvador','Fortaleza'],
  'Canada': ['Toronto','Montreal','Vancouver','Calgary','Edmonton','Ottawa'],
  'China': ['Beijing','Shanghai','Shenzhen','Guangzhou','Chengdu','Hangzhou'],
  'Egypt': ['Cairo','Alexandria','Giza','Port Said','Suez','Luxor','Aswan'],
  'France': ['Paris','Marseille','Lyon','Toulouse','Nice','Nantes','Bordeaux'],
  'Germany': ['Berlin','Hamburg','Munich','Cologne','Frankfurt','Stuttgart'],
  'India': ['Mumbai','Delhi','Bangalore','Hyderabad','Chennai','Kolkata','Pune'],
  'Indonesia': ['Jakarta','Surabaya','Bandung','Medan','Semarang'],
  'Iran': ['Tehran','Mashhad','Isfahan','Karaj','Tabriz','Shiraz'],
  'Iraq': ['Baghdad','Basra','Mosul','Erbil','Sulaymaniyah','Najaf'],
  'Italy': ['Rome','Milan','Naples','Turin','Palermo','Genoa','Bologna'],
  'Japan': ['Tokyo','Osaka','Yokohama','Nagoya','Sapporo','Kyoto','Fukuoka'],
  'Jordan': ['Amman','Zarqa','Irbid','Aqaba','Madaba'],
  'Kenya': ['Nairobi','Mombasa','Kisumu','Nakuru','Eldoret'],
  'Kuwait': ['Kuwait City','Salmiya','Hawalli','Farwaniya','Jahra'],
  'Lebanon': ['Beirut','Tripoli','Sidon','Tyre','Jounieh'],
  'Malaysia': ['Kuala Lumpur','George Town','Johor Bahru','Ipoh','Kota Kinabalu'],
  'Mexico': ['Mexico City','Guadalajara','Monterrey','Puebla','Tijuana'],
  'Morocco': ['Casablanca','Rabat','Fez','Marrakech','Agadir','Tangier'],
  'Nigeria': ['Lagos','Kano','Ibadan','Abuja','Port Harcourt','Benin City'],
  'Oman': ['Muscat','Salalah','Sohar','Nizwa','Sur'],
  'Pakistan': ['Karachi','Lahore','Faisalabad','Rawalpindi','Multan','Islamabad'],
  'Philippines': ['Manila','Quezon City','Cebu City','Davao','Caloocan'],
  'Qatar': ['Doha','Al Wakrah','Al Khor','Al Rayyan','Umm Salal'],
  'Russia': ['Moscow','Saint Petersburg','Novosibirsk','Yekaterinburg','Kazan'],
  'Saudi Arabia': ['Riyadh','Jeddah','Mecca','Medina','Dammam','Taif','Tabuk'],
  'South Africa': ['Johannesburg','Cape Town','Durban','Pretoria','Port Elizabeth'],
  'South Korea': ['Seoul','Busan','Incheon','Daegu','Daejeon','Gwangju'],
  'Spain': ['Madrid','Barcelona','Valencia','Seville','Zaragoza','Bilbao'],
  'Sudan': ['Khartoum','Omdurman','Port Sudan','Kassala','Nyala'],
  'Syria': ['Damascus','Aleppo','Homs','Latakia','Hama'],
  'Tunisia': ['Tunis','Sfax','Sousse','Gabes','Bizerte'],
  'Turkey': ['Istanbul','Ankara','Izmir','Bursa','Antalya','Adana'],
  'UAE': ['Dubai','Abu Dhabi','Sharjah','Ajman','Ras Al Khaimah','Fujairah'],
  'UK': ['London','Birmingham','Manchester','Leeds','Glasgow','Liverpool'],
  'USA': ['New York','Los Angeles','Chicago','Houston','Phoenix','Philadelphia','Dallas','San Antonio','San Diego','San Jose'],
  'Yemen': ["Sana'a",'Aden','Taiz','Al Hudaydah','Ibb','Dhamar'],
};

const GEO_SORTED_COUNTRIES = Object.keys(GEO_DATA).sort();

/**
 * Render <option> elements into a <select> and wire a country→city cascade.
 * @param {string} countrySelId - id of country <select>
 * @param {string} citySelId    - id of city <select>
 * @param {string} currentCountry - pre-selected country value (from loaded profile)
 * @param {string} currentCity    - pre-selected city value (from loaded profile)
 */
function initGeoSelects(countrySelId, citySelId, currentCountry, currentCity) {
  const countrySel = document.getElementById(countrySelId);
  const citySel    = document.getElementById(citySelId);
  if (!countrySel || !citySel) return;

  // Populate countries
  countrySel.innerHTML = '<option value="">— Country —</option>' +
    GEO_SORTED_COUNTRIES.map(c =>
      `<option value="${c}"${c === currentCountry ? ' selected' : ''}>${c}</option>`
    ).join('');

  // Populate cities for the initially-selected country
  function renderCities(country) {
    const cities = GEO_DATA[country] || [];
    citySel.innerHTML = '<option value="">— City —</option>' +
      cities.map(city =>
        `<option value="${city}"${city === currentCity ? ' selected' : ''}>${city}</option>`
      ).join('');
  }
  renderCities(currentCountry || '');

  // Cascade: when country changes, repopulate cities and clear selection
  countrySel.addEventListener('change', () => {
    currentCity = '';
    renderCities(countrySel.value);
  });
}

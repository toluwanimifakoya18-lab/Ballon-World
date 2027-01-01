// One athlete form, used by both sign-up and My account.
(function () {
  const states = ['Abia','Adamawa','Akwa Ibom','Anambra','Bauchi','Bayelsa','Benue','Borno','Cross River','Delta','Ebonyi','Edo','Ekiti','Enugu','FCT (Abuja)','Gombe','Imo','Jigawa','Kaduna','Kano','Katsina','Kebbi','Kogi','Kwara','Lagos','Nasarawa','Niger','Ogun','Ondo','Osun','Oyo','Plateau','Rivers','Sokoto','Taraba','Yobe','Zamfara','Outside Nigeria'];
  const pick = (label, name, items, required) => `<label>${label}<select name="${name}" ${required ? 'required' : ''}>` +
    '<option value="">Choose...</option>' + items.map(i => `<option>${i}</option>`).join('') + '</select></label>';
  document.getElementById('scoutFields').innerHTML =
    '<label>Organisation, club or agency<input type="text" name="organisation" maxlength="80" required></label>' +
    '<label>Sports you scout<input type="text" name="scout_sports" maxlength="100" placeholder="e.g. Football, Athletics" required></label>' +
    pick('Your state', 'state', states, true);
  document.getElementById('athleteFields').innerHTML =
    pick('Sport', 'sport', ['Football','Basketball','Athletics','Tennis','Volleyball','Badminton','Table tennis','Swimming','Boxing','Other'], true) +
    '<label>Position or event<input type="text" name="position" maxlength="40" placeholder="e.g. Striker, Point guard, 100m"></label>' +
    pick('Level', 'level', ['Beginner','Amateur','Academy','Semi-professional','Professional'], true) +
    pick('State', 'location', states, true) +
    '<label>Height in cm<input type="number" name="height_cm" min="80" max="250"></label>' +
    pick('Stronger side', 'dominant', ['Right','Left','Both']) +
    '<label>Skills<input type="text" name="skills" maxlength="200" placeholder="e.g. Speed, passing, free kicks"></label>' +
    '<label>Short bio (no phone, address or school)<textarea name="bio" maxlength="500" rows="4"></textarea></label>' +
    '<label>YouTube highlight link<input type="url" name="video_url" placeholder="https://youtube.com/..." pattern="https://(www\\.)?(youtube\\.com|youtu\\.be)/.*"></label>';
})();

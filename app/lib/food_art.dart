/// The bundled drawing for a dish, chosen from its name, for dishes without a
/// photo. The same rules as the website (crm/src/shared/foodArt.ts).
String foodArt(String name, {required bool isVeg}) => 'assets/food/${foodArtKey(name, isVeg: isVeg)}.webp';

String foodArtKey(String name, {required bool isVeg}) {
  final n = name.toLowerCase();
  bool has(String words) => RegExp(words).hasMatch(n);
  final kind = isVeg ? 'veg' : 'meat';

  if (has(r'thali|combo|platter|\bmeals?\b|tiffin')) {
    return has('deluxe|special|maha|royal|non') ? 'thali_big' : 'thali';
  }
  if (has('biry|pulao|pilaf')) {
    if (has('egg')) return 'biryani_egg';
    if (isVeg) return 'biryani_veg';
    return has('mutton|lamb|goat|keema') ? 'biryani_mutton' : 'biryani_meat';
  }
  if (has('naan|kulcha')) return 'naan';
  if (has('roti|paratha|chapati|phulka|puri|poori|bread|thepla|bhatura')) return 'roti';
  if (has(r'\b(chai|tea|coffee)\b')) return 'chai';
  if (has('gulab|jamun')) return 'jamun';
  if (has('rasgulla|rasmalai')) return 'rasgulla';
  if (has('kheer|raita|curd|dahi|lassi|chaas|buttermilk|milk|shake|ice ?cream|kulfi')) {
    return has('shake|lassi|ice|kulfi|kheer') ? 'kheer' : 'curd';
  }
  if (has('halwa|laddu|ladoo|barfi|burfi|jalebi|mithai|sweet')) return 'sweets';
  if (has('juice|soda|mojito|cooler|sharbat|drink|water')) return 'juice';
  if (has('salad|sprout')) return 'salad';
  if (has('idli')) return 'idli';
  if (has('roll|finger|dosa|frankie|wrap|fries|stick')) return 'rolls';
  if (has(r'\b65\b|manchur|lollipop')) return 'chicken_65';
  if (has('tikka|kebab|kabab|tandoor|seekh|grill|roast') && !has('masala|curry|gravy')) return 'tikka_$kind';
  if (has('samosa|pakora|pakoda|vada|bhaji|cutlet|momo|fritter|kachori|tikki|puff')) return 'samosa';
  if (has('noodle|chow|hakka|pasta|maggi|poha|upma')) return 'noodles';
  if (has('fried rice|jeera|khichdi')) return 'fried_rice';
  if (has('rice')) return 'rice';
  if (has('makhani|rajma|kala')) return 'makhani';
  if (has('dal|daal|sambar|rasam|kadhi|soup|shorba')) return 'dal';
  if (has('palak|saag|sarson|hariyali')) return 'palak_$kind';
  if (has('paneer')) return has('shahi|butter|malai') ? 'paneer_cream' : 'paneer';
  if (has('egg')) return 'egg';
  if (has('butter|makhan|korma')) return 'butter_$kind';
  if (has('mutton|lamb|goat|keema|rogan')) return 'mutton';
  if (has('chilli|chili')) return 'chilli_$kind';
  return 'curry_$kind';
}

/// Whole paise as rupees, e.g. 12000 -> "120", 9950 -> "99.50".
String rupees(int paise) {
  final whole = paise ~/ 100;
  final part = paise % 100;
  return part == 0 ? '$whole' : '$whole.${part.toString().padLeft(2, '0')}';
}

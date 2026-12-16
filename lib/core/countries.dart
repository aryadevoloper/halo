class Country {
  final String code;
  final String name;
  const Country(this.code, this.name);

  /// Bendera dari emoji regional indicator.
  String get flag => flagOf(code);
}

String flagOf(String code) {
  final c = code.toUpperCase();
  if (c.length != 2) return '🏳️';
  return String.fromCharCodes(c.codeUnits.map((u) => 0x1F1E6 + u - 65));
}

const countries = <Country>[
  Country('ID', 'Indonesia'),
  Country('MY', 'Malaysia'),
  Country('SG', 'Singapura'),
  Country('PH', 'Filipina'),
  Country('TH', 'Thailand'),
  Country('VN', 'Vietnam'),
  Country('BN', 'Brunei'),
  Country('KH', 'Kamboja'),
  Country('LA', 'Laos'),
  Country('MM', 'Myanmar'),
  Country('TL', 'Timor Leste'),
  Country('IN', 'India'),
  Country('PK', 'Pakistan'),
  Country('BD', 'Bangladesh'),
  Country('JP', 'Jepang'),
  Country('KR', 'Korea Selatan'),
  Country('CN', 'Tiongkok'),
  Country('HK', 'Hong Kong'),
  Country('TW', 'Taiwan'),
  Country('AU', 'Australia'),
  Country('NZ', 'Selandia Baru'),
  Country('SA', 'Arab Saudi'),
  Country('AE', 'Uni Emirat Arab'),
  Country('TR', 'Turki'),
  Country('EG', 'Mesir'),
  Country('RU', 'Rusia'),
  Country('DE', 'Jerman'),
  Country('FR', 'Prancis'),
  Country('ES', 'Spanyol'),
  Country('IT', 'Italia'),
  Country('NL', 'Belanda'),
  Country('GB', 'Inggris'),
  Country('US', 'Amerika Serikat'),
  Country('CA', 'Kanada'),
  Country('BR', 'Brasil'),
  Country('MX', 'Meksiko'),
  Country('AR', 'Argentina'),
  Country('ZA', 'Afrika Selatan'),
  Country('NG', 'Nigeria'),
];

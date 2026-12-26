const _plainLetters = {
  'İ': 'i', 'I': 'i', 'ı': 'i', 'Ş': 's', 'ş': 's', 'Ç': 'c', 'ç': 'c', 'Ğ': 'g', 'ğ': 'g', //
  'Ü': 'u', 'ü': 'u', 'Ö': 'o', 'ö': 'o', 'Â': 'a', 'â': 'a',
};

/// Lower-cases and drops Turkish accents, so that "SÜT", "süt" and "sut" match.
String foldText(String text) =>
    text.split('').map((letter) => _plainLetters[letter] ?? letter).join().toLowerCase();

import 'dart:math' as math;

/// Tipo de movimiento que se entiende de la frase dictada.
enum VoiceKind { expense, income, transfer }

/// Resultado de interpretar una frase dictada para registrar un movimiento.
///
/// El parser no sabe de cuentas ni categorías reales: recibe sus nombres y
/// devuelve el nombre que reconoció. La pantalla resuelve el nombre a la
/// entidad. [confident] es lo que decide si se puede guardar sin confirmar.
class VoiceParsedCommand {
  final VoiceKind? kind;
  final double? amount;

  /// 'DOP' o 'USD' si se dijo; `null` si no se mencionó la moneda.
  final String? currency;
  final String? categoryName;
  final String? accountName;
  final String? toAccountName;

  /// Lo que quedó de la frase, sin monto, moneda, cuentas, categoría ni verbos.
  final String note;

  /// Motivos por los que conviene pedir confirmación.
  final List<String> doubts;

  const VoiceParsedCommand({
    this.kind,
    this.amount,
    this.currency,
    this.categoryName,
    this.accountName,
    this.toAccountName,
    this.note = '',
    this.doubts = const [],
  });

  /// Se puede guardar directo (modo «guardar sin confirmar»): tipo y monto
  /// claros, cuenta y categoría resueltas y sin dudas.
  bool get confident {
    if (doubts.isNotEmpty) return false;
    if (kind == null || amount == null) return false;
    if (kind == VoiceKind.transfer) {
      return accountName != null &&
          toAccountName != null &&
          accountName != toAccountName;
    }
    return accountName != null && categoryName != null;
  }
}

class VoiceParser {
  const VoiceParser();

  static const _doubtsNoAmount = 'No entendí el monto.';
  static const _doubtsNoKind = 'No sé si es gasto, ingreso o transferencia.';
  static const _doubtsNoAccount = 'No entendí de qué cuenta.';
  static const _doubtsNoCategory = 'No reconocí la categoría.';
  static const _doubtsNoToAccount = 'No entendí la cuenta de destino.';
  static const _doubtsMixedKind = 'La frase mezcla gasto e ingreso.';

  /// Interpreta la frase. [expenseCategories], [incomeCategories] y [accounts]
  /// son los nombres visibles que hay en la app.
  VoiceParsedCommand parse(
    String transcript, {
    required List<String> expenseCategories,
    required List<String> incomeCategories,
    required List<String> accounts,
  }) {
    final text = _normalize(transcript);
    final tokens = text.isEmpty ? <String>[] : text.split(' ');

    final kind = _detectKind(tokens);
    final currency = _detectCurrency(tokens);
    final number = _detectAmount(tokens, currency);

    final categoryLists = kind == VoiceKind.expense
        ? expenseCategories
        : kind == VoiceKind.income
        ? incomeCategories
        : [...expenseCategories, ...incomeCategories];
    final categoryMatch = _matchName(tokens, categoryLists);

    final accountMatches = _matchNames(tokens, accounts);
    String? accountName;
    String? toAccountName;
    if (kind == VoiceKind.transfer) {
      final assigned = _assignTransferAccounts(tokens, accountMatches);
      accountName = assigned.$1;
      toAccountName = assigned.$2;
    } else if (accountMatches.isNotEmpty) {
      accountName = accountMatches.first.name;
    }

    final doubts = <String>[];
    if (number == null) doubts.add(_doubtsNoAmount);
    if (kind == null) doubts.add(_doubtsNoKind);
    if (_hasMixedKind(tokens)) doubts.add(_doubtsMixedKind);
    if (kind == VoiceKind.transfer) {
      if (accountName == null) doubts.add(_doubtsNoAccount);
      if (toAccountName == null) doubts.add(_doubtsNoToAccount);
      if (accountName != null &&
          toAccountName != null &&
          accountName == toAccountName) {
        doubts.add('Las cuentas de origen y destino son la misma.');
      }
    } else if (kind != null) {
      if (accountName == null) doubts.add(_doubtsNoAccount);
      if (categoryMatch == null) doubts.add(_doubtsNoCategory);
    }

    // Nota: lo que sobra de la frase.
    final consumed = <int>{
      if (number != null) ...number.tokenIndexes,
      ..._typeVerbIndexes(tokens),
      ..._currencyIndexes(tokens),
      if (categoryMatch != null) ...categoryMatch.indexes,
      ...accountMatches.expand((m) => m.indexes),
      ..._decimalConnectorIndexes(tokens, number),
    };
    final note = [
      for (var i = 0; i < tokens.length; i++)
        if (!consumed.contains(i) &&
            !_stopwords.contains(tokens[i]) &&
            !_numberWords.containsKey(tokens[i]))
          tokens[i],
    ].join(' ');

    return VoiceParsedCommand(
      kind: kind,
      amount: number?.value,
      currency: currency,
      categoryName: categoryMatch?.name,
      accountName: accountName,
      toAccountName: toAccountName,
      note: note,
      doubts: doubts,
    );
  }

  // ── Normalización ────────────────────────────────────────────────────────

  static const _accents = {
    'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', //
    'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e', //
    'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i', //
    'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o', //
    'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u', //
    'ñ': 'n', 'ç': 'c',
  };

  String _normalize(String text) {
    final buffer = StringBuffer();
    for (final rune in text.toLowerCase().runes) {
      final char = String.fromCharCode(rune);
      final mapped = _accents[char] ?? char;
      final isDigit = RegExp(r'[0-9]').hasMatch(mapped);
      final isLetter = RegExp(r'[a-z]').hasMatch(mapped);
      // Se conservan dígitos y letras; el punto/coma solo dentro de números.
      if (isDigit || isLetter) {
        buffer.write(mapped);
      } else if ((mapped == '.' || mapped == ',') &&
          buffer.isNotEmpty &&
          RegExp(r'[0-9]$').hasMatch(buffer.toString())) {
        buffer.write(mapped);
      } else {
        buffer.write(' ');
      }
    }
    return buffer.toString().split(RegExp(r'\s+')).where((t) => t.isNotEmpty).join(' ');
  }

  List<String> _nameTokens(String name) => _normalize(name).split(' ');

  // ── Tipo de movimiento ──────────────────────────────────────────────────

  static const _transferVerbs = {
    'transferi', 'transfiero', 'transferir', 'transferencia', 'pase', 'mande',
    'envie', 'movi', 'transfer', 'transferred', 'sent',
  };
  static const _expenseVerbs = {
    'gaste', 'pague', 'compre', 'gastado', 'pagado', 'comprado', 'gasto',
    'spent', 'paid', 'bought', 'purchased', 'purchase',
  };
  static const _incomeVerbs = {
    'recibi', 'cobre', 'gane', 'ingreso', 'ingresaron', 'ingrese', 'deposite',
    'deposito', 'received', 'earned', 'got', 'income',
  };
  static const _allVerbs = {
    ..._transferVerbs, ..._expenseVerbs, ..._incomeVerbs, 'me', 'pagaron',
  };

  VoiceKind? _detectKind(List<String> tokens) {
    var isTransfer = false;
    var isExpense = false;
    var isIncome = false;
    final set = tokens.toSet();
    for (final token in tokens) {
      if (_transferVerbs.contains(token) || token.startsWith('transfer')) {
        isTransfer = true;
      }
      if (_expenseVerbs.contains(token)) isExpense = true;
      if (_incomeVerbs.contains(token)) isIncome = true;
    }
    if (set.contains('me') && set.contains('pagaron')) isIncome = true;
    if (isTransfer) return VoiceKind.transfer;
    if (isExpense && isIncome) return VoiceKind.expense;
    if (isExpense) return VoiceKind.expense;
    if (isIncome) return VoiceKind.income;
    return null;
  }

  /// Hay verbo de gasto Y de ingreso en la misma frase.
  bool _hasMixedKind(List<String> tokens) {
    final hasExpense = tokens.any(_expenseVerbs.contains);
    final income = tokens.any(_incomeVerbs.contains) ||
        (tokens.contains('me') && tokens.contains('pagaron'));
    return hasExpense && income;
  }

  Set<int> _typeVerbIndexes(List<String> tokens) {
    return {
      for (var i = 0; i < tokens.length; i++)
        if (_allVerbs.contains(tokens[i]) ||
            tokens[i].startsWith('transfer') ||
            tokens[i] == 'pagaron')
          i,
    };
  }

  // ── Moneda ──────────────────────────────────────────────────────────────

  static const _dopWords = {'pesos', 'peso', 'dop'};
  static const _usdWords = {'dolares', 'dolar', 'dollars', 'dollar', 'bucks', 'usd', 'us'};

  String? _detectCurrency(List<String> tokens) {
    final set = tokens.toSet();
    if (set.intersection(_usdWords).isNotEmpty) return 'USD';
    if (set.intersection(_dopWords).isNotEmpty) return 'DOP';
    return null;
  }

  Set<int> _currencyIndexes(List<String> tokens) {
    return {
      for (var i = 0; i < tokens.length; i++)
        if (_dopWords.contains(tokens[i]) || _usdWords.contains(tokens[i])) i,
    };
  }

  // ── Monto ───────────────────────────────────────────────────────────────

  static const _numberWords = <String, int>{
    // español
    'cero': 0, 'uno': 1, 'un': 1, 'una': 1, 'dos': 2, 'tres': 3, 'cuatro': 4,
    'cinco': 5, 'seis': 6, 'siete': 7, 'ocho': 8, 'nueve': 9, 'diez': 10,
    'once': 11, 'doce': 12, 'trece': 13, 'catorce': 14, 'quince': 15,
    'dieciseis': 16, 'diecisiete': 17, 'dieciocho': 18, 'diecinueve': 19,
    'veinte': 20, 'veintiuno': 21, 'veintiun': 21, 'veintiuna': 21,
    'veintidos': 22, 'veintitres': 23, 'veinticuatro': 24, 'veinticinco': 25,
    'veintiseis': 26, 'veintisiete': 27, 'veintiocho': 28, 'veintinueve': 29,
    'treinta': 30, 'cuarenta': 40, 'cincuenta': 50, 'sesenta': 60,
    'setenta': 70, 'ochenta': 80, 'noventa': 90, 'cien': 100, 'ciento': 100,
    'doscientos': 200, 'doscientas': 200, 'trescientos': 300,
    'trescientas': 300, 'cuatrocientos': 400, 'cuatrocientas': 400,
    'quinientos': 500, 'quinientas': 500, 'seiscientos': 600,
    'seiscientas': 600, 'setecientos': 700, 'setecientas': 700,
    'ochocientos': 800, 'ochocientas': 800, 'novecientos': 900,
    'novecientas': 900, 'mil': 1000, 'millon': 1000000, 'millones': 1000000,
    // inglés básico (para cuando la app esté en inglés)
    'zero': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
    'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'eleven': 11,
    'twelve': 12, 'thirteen': 13, 'fourteen': 14, 'fifteen': 15,
    'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
    'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50, 'sixty': 60,
    'seventy': 70, 'eighty': 80, 'ninety': 90, 'hundred': 100,
    'thousand': 1000, 'million': 1000000,
  };

  static const _stopwords = {
    'de', 'del', 'a', 'al', 'en', 'para', 'por', 'con', 'el', 'la', 'los',
    'las', 'mi', 'mis', 'este', 'esta', 'hoy', 'que', 'y', 'e', 'o', 'se',
    'from', 'to', 'the', 'for', 'on', 'at', 'in', 'my', 'of',
  };

  static final _digitPattern = RegExp(r'^\d+(?:[.,]\d+)?$');

  /// Primer número de la frase, con preferencias: junto a la moneda, después
  /// del verbo, y penalizando números chicos precedidos de «el»/«a las».
  _AmountMatch? _detectAmount(List<String> tokens, String? currency) {
    final matches = <_AmountMatch>[];
    final skipped = <int>{};
    var i = 0;
    while (i < tokens.length) {
      if (skipped.contains(i)) {
        i++;
        continue;
      }
      final token = tokens[i];
      if (_numberWords.containsKey(token)) {
        // Frase de números en palabras («dos mil quinientos», «treinta y uno»).
        var j = i;
        var value = 0.0;
        var lastNumberIndex = i;
        while (j < tokens.length) {
          final t = tokens[j];
          if (t == 'y' && j > i && j + 1 < tokens.length &&
              _numberWords.containsKey(tokens[j + 1])) {
            j++;
            continue;
          }
          final w = _numberWords[t];
          if (w == null) break;
          if (w == 1000) {
            value = (value == 0 ? 1.0 : value) * 1000;
          } else if (w >= 1000000) {
            value = (value == 0 ? 1.0 : value) * w;
          } else {
            value += w;
          }
          lastNumberIndex = j;
          j++;
        }
        final decimal = _decimalFraction(tokens, lastNumberIndex);
        skipped.addAll(decimal.indexes);
        matches.add(
          _AmountMatch(
            value: value + decimal.value,
            start: i,
            end: j - 1,
            indexes: {..._range(i, j - 1), ...decimal.indexes},
            tokenIndexes: {..._range(i, j - 1), ...decimal.indexes},
          ),
        );
        i = j;
        continue;
      }
      if (_digitPattern.hasMatch(token)) {
        final value = _parseDigitToken(token);
        final decimal = _decimalFraction(tokens, i);
        skipped.addAll(decimal.indexes);
        matches.add(
          _AmountMatch(
            value: value + decimal.value,
            start: i,
            end: i,
            indexes: {i, ...decimal.indexes},
            tokenIndexes: {i, ...decimal.indexes},
          ),
        );
        i++;
        continue;
      }
      i++;
    }

    if (matches.isEmpty) return null;

    var best = matches.first;
    var bestScore = -1;
    for (final match in matches) {
      var score = 0;
      final next = tokens.sublist(
        match.end + 1,
        math.min(tokens.length, match.end + 3),
      );
      final previous = tokens.sublist(
        math.max(0, match.start - 2),
        match.start,
      );
      if (next.any(_dopWords.contains) || next.any(_usdWords.contains)) {
        score += 2;
      } else if (previous.any(_dopWords.contains) ||
          previous.any(_usdWords.contains)) {
        score += 1;
      }
      if (previous.any(
        (t) =>
            _expenseVerbs.contains(t) ||
            _incomeVerbs.contains(t) ||
            _transferVerbs.contains(t) ||
            t.startsWith('transfer'),
      )) {
        score += 1;
      }
      if (previous.contains('el') ||
          previous.contains('las') ||
          previous.contains('los')) {
        score -= 1;
      }
      if (previous.contains('de') || previous.contains('por')) score += 1;
      if (score > bestScore) {
        bestScore = score;
        best = match;
      }
    }
    return best;
  }

  Iterable<int> _range(int start, int end) sync* {
    for (var i = start; i <= end; i++) {
      yield i;
    }
  }

  /// «cincuenta con cincuenta» / «50 con 5» / «doce punto treinta».
  ({double value, Set<int> indexes}) _decimalFraction(
    List<String> tokens,
    int afterIndex,
  ) {
    final connector = afterIndex + 1;
    if (connector >= tokens.length) {
      return (value: 0, indexes: {});
    }
    final token = tokens[connector];
    if (token != 'con' && token != 'punto' && token != 'coma') {
      return (value: 0, indexes: {});
    }
    // Siguiente número (cifra o una palabra; solo la primera).
    final next = connector + 1;
    if (next >= tokens.length) return (value: 0, indexes: {});
    double? fraction;
    if (_digitPattern.hasMatch(tokens[next])) {
      fraction = _parseDigitToken(tokens[next]);
    } else {
      final word = _numberWords[tokens[next]];
      if (word != null && word < 100) fraction = word.toDouble();
    }
    if (fraction == null) return (value: 0, indexes: {});
    final indexes = {connector, next};
    // Si la fracción se dijo en palabras compuestas («con treinta y cinco»).
    var last = next;
    var end = next;
    if (!_digitPattern.hasMatch(tokens[next])) {
      var j = next + 1;
      while (j < tokens.length) {
        final t = tokens[j];
        if (t == 'y' && j + 1 < tokens.length &&
            _numberWords.containsKey(tokens[j + 1])) {
          j++;
          continue;
        }
        final w = _numberWords[t];
        if (w == null || w >= 1000) break;
        fraction = fraction! + w;
        indexes.add(j);
        last = j;
        j++;
      }
      end = last;
    }
    return (value: fraction! / 100, indexes: {...indexes, end});
  }

  Set<int> _decimalConnectorIndexes(
    List<String> tokens,
    _AmountMatch? number,
  ) {
    if (number == null) return {};
    final connector = number.end + 1;
    if (connector < tokens.length &&
        (tokens[connector] == 'con' ||
            tokens[connector] == 'punto' ||
            tokens[connector] == 'coma')) {
      return {connector};
    }
    return {};
  }

  double _parseDigitToken(String token) {
    if (token.contains(',') || token.contains('.')) {
      final parts = token.split(RegExp(r'[.,]'));
      // «2,000» es dos mil (separador de miles), no dos con cero.
      if (parts.length == 2 && parts[1].length == 3 && parts[0].length <= 3) {
        return double.parse('${parts[0]}${parts[1]}');
      }
      return double.parse('${parts[0]}.${parts[1]}');
    }
    return double.parse(token);
  }

  // ── Nombres (cuentas y categorías) ──────────────────────────────────────

  _NameMatch? _matchName(List<String> tokens, List<String> names) {
    final matches = _matchNames(tokens, names);
    if (matches.isEmpty) return null;
    matches.sort((a, b) => b.nameTokens.length.compareTo(a.nameTokens.length));
    return matches.first;
  }

  List<_NameMatch> _matchNames(List<String> tokens, List<String> names) {
    final result = <_NameMatch>[];
    final seen = <String>{};
    for (final name in names) {
      final normalized = _nameTokens(name);
      if (normalized.isEmpty || normalized.every((t) => t.isEmpty)) continue;
      for (var i = 0; i <= tokens.length - normalized.length; i++) {
        var fits = true;
        for (var k = 0; k < normalized.length; k++) {
          if (tokens[i + k] != normalized[k]) {
            fits = false;
            break;
          }
        }
        if (fits && seen.add('$name@$i')) {
          result.add(
            _NameMatch(
              name: name,
              indexes: {for (var k = 0; k < normalized.length; k++) i + k},
              start: i,
            ),
          );
          break; // una vez por nombre
        }
      }
    }
    result.sort((a, b) => a.start.compareTo(b.start));
    return result;
  }

  /// Para una transferencia: «de X a Y» o, si no hay preposiciones, el orden
  /// de aparición (primera = origen, segunda = destino).
  (String?, String?) _assignTransferAccounts(
    List<String> tokens,
    List<_NameMatch> matches,
  ) {
    if (matches.isEmpty) return (null, null);
    String? origin;
    String? destination;
    for (final match in matches) {
      final before = match.start > 0 ? tokens[match.start - 1] : '';
      final fromWord = before == 'de' || before == 'desde' || before == 'del';
      final toWord = before == 'a' || before == 'al' || before == 'hacia' ||
          before == 'en' || before == 'para';
      if (toWord && destination == null) {
        destination = match.name;
      } else if (fromWord && origin == null) {
        origin = match.name;
      }
    }
    for (final match in matches) {
      if (origin == null) {
        origin = match.name;
        continue;
      }
      if (destination == null && match.name != origin) {
        destination = match.name;
      }
    }
    return (origin, destination);
  }
}

class _AmountMatch {
  final double value;
  final int start;
  final int end;
  final Set<int> indexes;
  final Set<int> tokenIndexes;

  const _AmountMatch({
    required this.value,
    required this.start,
    required this.end,
    required this.indexes,
    required this.tokenIndexes,
  });
}

class _NameMatch {
  final String name;
  final Set<int> indexes;
  final int start;

  const _NameMatch({
    required this.name,
    required this.indexes,
    required this.start,
  });
}

extension on _NameMatch {
  List<String> get nameTokens => name.split(' ');
}

/// Generic reader for CIF 1.1 / mmCIF text: turns a file into categories of
/// rows (`_atom_site`, `_chem_comp_atom`, ...), whether each category is
/// written as a `loop_` table or as `_category.key value` pairs.
///
/// Lexical rules follow CIF 1.1:
/// - `;` at the start of a line opens a multi-line text field that ends at
///   the next line starting with `;`.
/// - A quoted string ends only at a matching quote followed by whitespace or
///   end of input, so `'N,N'-dimethyl'` and `"C1'"` read correctly.
/// - `#` starts a comment only where a token could start.
/// - Quoted values are always data, never tags or keywords.
library;

class CifDocument {
  final Map<String, CifCategory> _categories;

  CifDocument._(this._categories);

  /// The category named [name] (with or without the leading `_`), or null.
  CifCategory? operator [](String name) =>
      _categories[name.startsWith('_') ? name.substring(1) : name];

  Iterable<String> get categoryNames => _categories.keys;

  /// Parses [text]. Only the first data block is read.
  factory CifDocument.parse(String text) {
    final categories = <String, _CategoryBuilder>{};
    final lexer = _Lexer(text);
    var blocks = 0;

    _CategoryBuilder builderFor(String tag) {
      final dot = tag.indexOf('.');
      final category = dot < 0 ? tag.substring(1) : tag.substring(1, dot);
      return categories.putIfAbsent(category, _CategoryBuilder.new);
    }

    String field(String tag) {
      final dot = tag.indexOf('.');
      return dot < 0 ? '' : tag.substring(dot + 1);
    }

    var token = lexer.next();
    while (token != null) {
      if (!token.quoted) {
        final lower = token.value.toLowerCase();
        if (lower.startsWith('data_')) {
          if (++blocks > 1) break;
          token = lexer.next();
          continue;
        }
        if (lower == 'loop_') {
          final tags = <String>[];
          token = lexer.next();
          while (token != null && token.isTag) {
            tags.add(token.value);
            token = lexer.next();
          }
          if (tags.isEmpty) continue;
          final builder = builderFor(tags.first);
          final columns = [for (final t in tags) field(t)];
          final values = <String>[];
          while (token != null && !token.endsLoop) {
            values.add(token.value);
            token = lexer.next();
          }
          builder.addLoop(columns, values);
          continue;
        }
        if (token.isTag) {
          final tag = token.value;
          token = lexer.next();
          if (token == null || (token.isTag || token.endsLoop)) continue;
          builderFor(tag).addPair(field(tag), token.value);
          token = lexer.next();
          continue;
        }
      }
      token = lexer.next();
    }

    return CifDocument._({
      for (final e in categories.entries) e.key: e.value.build(),
    });
  }
}

/// One category: a table with named columns.
class CifCategory {
  final List<String> columns;
  final List<String> _values;
  final Map<String, int> _index;

  CifCategory._(this.columns, this._values)
    : _index = {for (var i = 0; i < columns.length; i++) columns[i]: i};

  int get rowCount => columns.isEmpty ? 0 : _values.length ~/ columns.length;

  /// Column position of [name], or null when the category lacks it.
  int? column(String name) => _index[name];

  bool has(String name) => _index.containsKey(name);

  /// Raw value at [row], [column]; `?` and `.` mean unknown / not applicable.
  String value(int row, int column) => _values[row * columns.length + column];

  /// Value of [name] in [row], or null when missing, `?` or `.`.
  String? get(int row, String name) {
    final c = _index[name];
    if (c == null) return null;
    final v = value(row, c);
    return (v == '?' || v == '.') ? null : v;
  }

  /// First row's value of [name], for key-value categories like `_struct`.
  String? single(String name) => rowCount == 0 ? null : get(0, name);
}

class _CategoryBuilder {
  final List<String> columns = [];
  final List<String> values = [];
  final Map<String, String> pairs = {};

  void addLoop(List<String> cols, List<String> vals) {
    columns
      ..clear()
      ..addAll(cols);
    final whole = vals.length - vals.length % cols.length; // drop partial row
    values
      ..clear()
      ..addAll(vals.take(whole));
  }

  void addPair(String key, String value) => pairs[key] = value;

  CifCategory build() {
    if (columns.isNotEmpty) return CifCategory._(columns, values);
    return CifCategory._(pairs.keys.toList(), pairs.values.toList());
  }
}

class _Token {
  final String value;
  final bool quoted;

  const _Token(this.value, this.quoted);

  bool get isTag => !quoted && value.startsWith('_');

  /// Ends a loop's values: a tag, another loop, or a block/frame keyword.
  bool get endsLoop {
    if (quoted) return false;
    if (isTag) return true;
    final lower = value.toLowerCase();
    return lower == 'loop_' ||
        lower == 'stop_' ||
        lower == 'global_' ||
        lower.startsWith('data_') ||
        lower.startsWith('save_');
  }
}

class _Lexer {
  static const int _tab = 9, _lf = 10, _cr = 13, _space = 32;
  static const int _hash = 35, _dquote = 34, _squote = 39, _semi = 59;

  final String text;
  int _i = 0;

  _Lexer(this.text);

  static bool _isSpace(int c) =>
      c == _space || c == _tab || c == _lf || c == _cr;

  bool _atLineStart(int i) {
    if (i == 0) return true;
    final p = text.codeUnitAt(i - 1);
    return p == _lf || p == _cr;
  }

  _Token? next() {
    final len = text.length;
    while (_i < len) {
      final c = text.codeUnitAt(_i);

      if (c == _semi && _atLineStart(_i)) {
        final start = ++_i;
        while (_i < len &&
            !(text.codeUnitAt(_i) == _semi && _atLineStart(_i))) {
          _i++;
        }
        final value = text.substring(start, _i).trim();
        if (_i < len) _i++; // closing ';'
        return _Token(value, true);
      }

      if (_isSpace(c)) {
        _i++;
        continue;
      }

      if (c == _hash) {
        while (_i < len) {
          final d = text.codeUnitAt(_i);
          if (d == _lf || d == _cr) break;
          _i++;
        }
        continue;
      }

      if (c == _dquote || c == _squote) {
        final start = ++_i;
        while (_i < len &&
            !(text.codeUnitAt(_i) == c &&
                (_i + 1 == len || _isSpace(text.codeUnitAt(_i + 1))))) {
          _i++;
        }
        final value = text.substring(start, _i);
        if (_i < len) _i++; // closing quote
        return _Token(value, true);
      }

      final start = _i;
      while (_i < len && !_isSpace(text.codeUnitAt(_i))) {
        _i++;
      }
      return _Token(text.substring(start, _i), false);
    }
    return null;
  }
}

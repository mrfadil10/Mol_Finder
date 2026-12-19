/// One-letter codes for residues, for the sequence bar.
class ResidueCodes {
  ResidueCodes._();

  static const Map<String, String> _codes = {
    // The 20 standard amino acids.
    'ALA': 'A', 'ARG': 'R', 'ASN': 'N', 'ASP': 'D', 'CYS': 'C',
    'GLN': 'Q', 'GLU': 'E', 'GLY': 'G', 'HIS': 'H', 'ILE': 'I',
    'LEU': 'L', 'LYS': 'K', 'MET': 'M', 'PHE': 'F', 'PRO': 'P',
    'SER': 'S', 'THR': 'T', 'TRP': 'W', 'TYR': 'Y', 'VAL': 'V',
    // Rarer ones, and common modified residues mapped to their parent.
    'SEC': 'U', 'PYL': 'O', 'MSE': 'M', 'HYP': 'P', 'SEP': 'S',
    'TPO': 'T', 'PTR': 'Y', 'CSO': 'C', 'MLY': 'K', 'KCX': 'K',
    // DNA and RNA.
    'DA': 'A', 'DC': 'C', 'DG': 'G', 'DT': 'T', 'DU': 'U',
    'A': 'A', 'C': 'C', 'G': 'G', 'U': 'U', 'T': 'T',
  };

  /// "ALA" -> "A"; unknown residues -> "X".
  static String oneLetter(String name) => _codes[name.toUpperCase()] ?? 'X';
}

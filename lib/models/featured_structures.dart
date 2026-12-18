/// Entries shown on the Structures tab, chosen to show off what the viewer
/// does: ligands in pockets, β-sheets, nucleic acids, and one large complex.
class FeaturedStructure {
  final String id;
  final String name;
  final String description;

  const FeaturedStructure(this.id, this.name, this.description);
}

const featuredStructures = [
  FeaturedStructure(
    '4HHB',
    'Hemoglobin',
    'Four chains, each holding a heme group that carries oxygen.',
  ),
  FeaturedStructure(
    '1HSG',
    'HIV-1 protease + indinavir',
    'An HIV drug (MK1) bound between the two halves of the enzyme.',
  ),
  FeaturedStructure(
    '6LU7',
    'SARS-CoV-2 main protease',
    'The COVID-19 protease with the inhibitor N3 in its active site.',
  ),
  FeaturedStructure(
    '1STP',
    'Streptavidin + biotin',
    'One of the strongest non-covalent bonds known in nature.',
  ),
  FeaturedStructure(
    '1GFL',
    'Green fluorescent protein',
    'A barrel of β-strands around its light-emitting chromophore.',
  ),
  FeaturedStructure(
    '1BNA',
    'B-DNA dodecamer',
    'The Dickerson–Drew dodecamer: a full turn of the double helix.',
  ),
  FeaturedStructure(
    '1TUP',
    'p53 tumor suppressor + DNA',
    'The "guardian of the genome" gripping its DNA target.',
  ),
  FeaturedStructure(
    '7BV2',
    'SARS-CoV-2 polymerase + remdesivir',
    'The virus\'s RNA copying machine with remdesivir in the RNA.',
  ),
  FeaturedStructure(
    '1CRN',
    'Crambin',
    'A tiny 46-residue plant protein, solved at very high resolution.',
  ),
  FeaturedStructure(
    '1AON',
    'GroEL–GroES chaperonin',
    'About 59,000 atoms in 21 chains: the renderer\'s stress test.',
  ),
];

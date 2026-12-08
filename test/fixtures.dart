import 'package:spray_diary/domain/decimal.dart';
import 'package:spray_diary/domain/model.dart';

/// The worked example from the README and the explainer page. Product names,
/// actives, PHIs and limits are made up for the example; they are not any
/// real label.
final fungicideA = Product(
  id: 'p-a',
  name: 'Fungicide A',
  actives: ['Active A'],
  phiDays: 30,
  registrationNo: 'REG-A-001',
  maxRateMilli: 2000, // 2 ml/L
  maxApplications: 2,
  minIntervalDays: 10,
  labelCrops: ['Grapes'],
);

final insecticideB = Product(
  id: 'p-b',
  name: 'Insecticide B',
  actives: ['Active B'],
  phiDays: 7,
  registrationNo: 'REG-B-002',
  basis: DoseBasis.perAcre,
  maxRateMilli: 300000, // 300 ml/acre
  maxApplications: 3,
  labelCrops: ['Grapes', 'Chilli'],
);

final fungicideC = Product(
  id: 'p-c',
  name: 'Fungicide C',
  actives: ['Active C1', 'Active C2'],
  phiDays: 14,
  registrationNo: 'REG-C-003',
  unit: ProductUnit.g,
  basis: DoseBasis.perHectare,
  maxRateMilli: 500000, // 500 g/ha
);

Application spray(
  String id,
  String date,
  Product p,
  int rateMilli, {
  int waterMilli = 400000,
  String operator = 'Ravi K',
  String target = 'Downy mildew',
}) => Application(
  id: id,
  date: date,
  product: p,
  rateMilli: rateMilli,
  waterMilli: p.basis == DoseBasis.perLitre ? waterMilli : 0,
  operator: operator,
  target: target,
);

final lotG01 = HarvestLot(
  id: 'l-1',
  code: 'G-01',
  date: '2026-03-06',
  buyer: 'Example Fresh Imports',
  market: 'EU',
);

final lotG02 = HarvestLot(
  id: 'l-2',
  code: 'G-02',
  date: '2026-03-12',
  buyer: 'Example Fresh Imports',
  market: 'EU',
  residues: [
    ResidueResult(id: 'r-1', active: 'Active A', mrl: 100, mrlSource: 'EU'),
    ResidueResult(
      id: 'r-2',
      active: 'Active B',
      detected: 80, // 0.008 mg/kg
      mrl: 100, // 0.01 mg/kg
      mrlSource: 'EU',
      lab: 'Example Residue Lab',
      reportNo: 'ERL-2026-0412',
    ),
    ResidueResult(
      id: 'r-3',
      active: 'Active C1',
      detected: 200,
      mrl: 500,
      mrlSource: 'EU',
    ),
  ],
);

/// Block B-3: 2.5 acres of Thompson Seedless grapes, four sprays.
Block exampleBlock() =>
    Block(
      id: 'b-1',
      name: 'B-3 East',
      crop: 'Grapes',
      variety: 'Thompson Seedless',
      season: 'Fruiting 2025-26',
      areaMilli: 2500,
      areaUnit: AreaUnit.acre,
    ).copyWith(
      applications: [
        spray('a-1', '2026-01-05', fungicideA, 2000),
        spray('a-2', '2026-01-20', fungicideA, 2000),
        spray(
          'a-3',
          '2026-02-10',
          fungicideC,
          450000,
          target: 'Powdery mildew',
        ),
        spray('a-4', '2026-03-02', insecticideB, 250000, target: 'Thrips'),
      ],
      lots: [lotG01, lotG02],
    );

Book exampleBook() => Book(
  grower: 'Example Grape Growers FPO',
  gapId: 'GGN 0000000000000',
  products: [fungicideA, insecticideB, fungicideC],
  blocks: [exampleBlock()],
);

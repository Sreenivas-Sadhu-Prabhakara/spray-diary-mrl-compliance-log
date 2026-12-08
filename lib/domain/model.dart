/// The spray diary: products as their labels describe them, blocks (one crop
/// cycle on one plot) with every spray logged on them, and harvest lots taken
/// from each block with their residue test results.
///
/// Every class is immutable; every change returns a new [Book]. Invalid input
/// is refused with a [DiaryException] whose message is shown to the user.
///
/// Pure Dart: nothing in `lib/domain/` imports Flutter.
library;

import 'dates.dart';
import 'decimal.dart';

class DiaryException implements Exception {
  const DiaryException(this.message);
  final String message;
  @override
  String toString() => message;
}

void _require(bool ok, String message) {
  if (!ok) throw DiaryException(message);
}

/// Active-ingredient and crop names compared without case or extra spaces.
String norm(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// `a, b; c` → `[a, b, c]`, blanks dropped.
List<String> splitList(String raw) => raw
    .split(RegExp(r'[,;\n]'))
    .map((s) => s.trim().replaceAll(RegExp(r'\s+'), ' '))
    .where((s) => s.isNotEmpty)
    .toList();

/// How the label states the dose.
enum DoseBasis {
  perLitre('per litre of spray', '/L'),
  perAcre('per acre', '/acre'),
  perHectare('per hectare', '/ha');

  const DoseBasis(this.label, this.short);
  final String label;
  final String short;

  static DoseBasis byName(String? n) =>
      values.firstWhere((v) => v.name == n, orElse: () => perLitre);

  /// The area unit a per-area dose is stated in; null for per litre.
  AreaUnit? get areaUnit => switch (this) {
    perLitre => null,
    perAcre => AreaUnit.acre,
    perHectare => AreaUnit.hectare,
  };
}

/// What the product is measured in.
enum ProductUnit {
  ml('ml'),
  g('g');

  const ProductUnit(this.symbol);
  final String symbol;

  static ProductUnit byName(String? n) =>
      values.firstWhere((v) => v.name == n, orElse: () => ml);
}

int? _intOrNull(Object? v) => v is int ? v : null;
String _str(Object? v) => v is String ? v : '';
List<String> _strList(Object? v) =>
    v is List ? v.whereType<String>().toList() : const [];
List<Map<String, Object?>> _maps(Object? v) => v is List
    ? v.whereType<Map>().map((m) => m.cast<String, Object?>()).toList()
    : const [];

/// A plant-protection product as its label (and the buyer) describe it. Only
/// [name], [actives] and [phiDays] are required; every other limit is checked
/// only when entered.
class Product {
  Product({
    required this.id,
    required this.name,
    required this.actives,
    required this.phiDays,
    this.registrationNo = '',
    this.unit = ProductUnit.ml,
    this.basis = DoseBasis.perLitre,
    this.maxRateMilli,
    this.maxApplications,
    this.minIntervalDays,
    this.labelCrops = const [],
    this.notes = '',
  }) {
    _require(id.isNotEmpty, 'Product needs an id');
    _require(name.trim().isNotEmpty, 'Enter the product (trade) name');
    _require(actives.isNotEmpty, 'Enter at least one active ingredient');
    _require(
      phiDays >= 0 && phiDays <= 365,
      'Pre-harvest interval must be 0–365 days',
    );
    _require(
      maxRateMilli == null || maxRateMilli! > 0,
      'Maximum label dose must be more than zero',
    );
    _require(
      maxApplications == null || maxApplications! >= 1,
      'Maximum sprays must be at least 1',
    );
    _require(
      minIntervalDays == null ||
          (minIntervalDays! >= 1 && minIntervalDays! <= 365),
      'Interval between sprays must be 1–365 days',
    );
  }

  final String id;
  final String name;
  final List<String> actives;

  /// Pre-harvest interval from the label, whole days.
  final int phiDays;

  /// Registration number as printed on the label (CIB&RC in India, FPA in
  /// the Philippines). Recorded, never verified.
  final String registrationNo;
  final ProductUnit unit;
  final DoseBasis basis;

  /// Highest label dose in thousandths of [unit] per [basis].
  final int? maxRateMilli;
  final int? maxApplications;
  final int? minIntervalDays;

  /// Crops the label covers. Empty means "not entered", not "none".
  final List<String> labelCrops;
  final String notes;

  String get activesText => actives.join(' + ');
  String get rateUnit => '${unit.symbol}${basis.short}';

  bool coversCrop(String crop) =>
      labelCrops.isEmpty || labelCrops.any((c) => norm(c) == norm(crop));

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'actives': actives,
    'phi': phiDays,
    'reg': registrationNo,
    'unit': unit.name,
    'basis': basis.name,
    'maxRate': maxRateMilli,
    'maxApps': maxApplications,
    'interval': minIntervalDays,
    'crops': labelCrops,
    'notes': notes,
  };

  static Product fromJson(Map<String, Object?> j) => Product(
    id: _str(j['id']),
    name: _str(j['name']),
    actives: _strList(j['actives']),
    phiDays: _intOrNull(j['phi']) ?? -1,
    registrationNo: _str(j['reg']),
    unit: ProductUnit.byName(j['unit'] as String?),
    basis: DoseBasis.byName(j['basis'] as String?),
    maxRateMilli: _intOrNull(j['maxRate']),
    maxApplications: _intOrNull(j['maxApps']),
    minIntervalDays: _intOrNull(j['interval']),
    labelCrops: _strList(j['crops']),
    notes: _str(j['notes']),
  );
}

/// One spray as it happened. The product is copied in, so editing the
/// library later never rewrites the diary.
class Application {
  Application({
    required this.id,
    required this.date,
    required this.product,
    required this.rateMilli,
    this.waterMilli = 0,
    this.target = '',
    this.operator = '',
    this.equipment = '',
    this.weather = '',
    this.notes = '',
  }) {
    _require(id.isNotEmpty, 'Spray needs an id');
    _require(isDate(date), 'Enter the spray date as yyyy-mm-dd');
    _require(rateMilli > 0, 'Enter the dose used');
    _require(waterMilli >= 0, 'Water volume cannot be negative');
    _require(
      product.basis != DoseBasis.perLitre || waterMilli > 0,
      'Enter the litres of spray solution',
    );
  }

  final String id;
  final String date;
  final Product product;

  /// Dose used, thousandths of the product's unit per its basis.
  final int rateMilli;

  /// Litres of spray solution, thousandths.
  final int waterMilli;
  final String target;
  final String operator;
  final String equipment;
  final String weather;
  final String notes;

  /// First day the crop may be harvested after this spray.
  String get safeFrom => addDays(date, product.phiDays);

  Map<String, Object?> toJson() => {
    'id': id,
    'date': date,
    'product': product.toJson(),
    'rate': rateMilli,
    'water': waterMilli,
    'target': target,
    'operator': operator,
    'equipment': equipment,
    'weather': weather,
    'notes': notes,
  };

  static Application fromJson(Map<String, Object?> j) => Application(
    id: _str(j['id']),
    date: _str(j['date']),
    product: Product.fromJson(
      (j['product'] as Map?)?.cast<String, Object?>() ?? const {},
    ),
    rateMilli: _intOrNull(j['rate']) ?? 0,
    waterMilli: _intOrNull(j['water']) ?? 0,
    target: _str(j['target']),
    operator: _str(j['operator']),
    equipment: _str(j['equipment']),
    weather: _str(j['weather']),
    notes: _str(j['notes']),
  );
}

/// One line of a residue test report for a lot.
class ResidueResult {
  ResidueResult({
    required this.id,
    required this.active,
    this.detected,
    this.mrl,
    this.mrlSource = '',
    this.lab = '',
    this.reportNo = '',
  }) {
    _require(id.isNotEmpty, 'Result needs an id');
    _require(active.trim().isNotEmpty, 'Enter the active ingredient tested');
    _require(detected == null || detected! >= 0, 'Residue cannot be negative');
    _require(mrl == null || mrl! > 0, 'MRL must be more than zero');
  }

  final String id;
  final String active;

  /// mg/kg in ten-thousandths; null = not detected (below the lab's LOQ).
  final int? detected;

  /// The limit for the destination market, mg/kg in ten-thousandths.
  final int? mrl;

  /// Where the MRL comes from (e.g. "EU", "Codex", "FSSAI"), as entered.
  final String mrlSource;
  final String lab;
  final String reportNo;

  bool get exceeds => detected != null && mrl != null && detected! > mrl!;

  Map<String, Object?> toJson() => {
    'id': id,
    'active': active,
    'detected': detected,
    'mrl': mrl,
    'source': mrlSource,
    'lab': lab,
    'report': reportNo,
  };

  static ResidueResult fromJson(Map<String, Object?> j) => ResidueResult(
    id: _str(j['id']),
    active: _str(j['active']),
    detected: _intOrNull(j['detected']),
    mrl: _intOrNull(j['mrl']),
    mrlSource: _str(j['source']),
    lab: _str(j['lab']),
    reportNo: _str(j['report']),
  );
}

/// A harvest (or picking) taken from a block, planned or done.
class HarvestLot {
  HarvestLot({
    required this.id,
    required this.code,
    required this.date,
    this.harvested = false,
    this.buyer = '',
    this.market = '',
    this.notes = '',
    this.residues = const [],
  }) {
    _require(id.isNotEmpty, 'Lot needs an id');
    _require(code.trim().isNotEmpty, 'Enter a lot code');
    _require(isDate(date), 'Enter the harvest date as yyyy-mm-dd');
  }

  final String id;
  final String code;

  /// Planned date until [harvested], then the actual date.
  final String date;
  final bool harvested;
  final String buyer;

  /// Destination market (e.g. "EU", "UAE", "domestic").
  final String market;
  final String notes;
  final List<ResidueResult> residues;

  HarvestLot copyWith({
    String? code,
    String? date,
    bool? harvested,
    String? buyer,
    String? market,
    String? notes,
    List<ResidueResult>? residues,
  }) => HarvestLot(
    id: id,
    code: code ?? this.code,
    date: date ?? this.date,
    harvested: harvested ?? this.harvested,
    buyer: buyer ?? this.buyer,
    market: market ?? this.market,
    notes: notes ?? this.notes,
    residues: residues ?? this.residues,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'code': code,
    'date': date,
    'harvested': harvested,
    'buyer': buyer,
    'market': market,
    'notes': notes,
    'residues': [for (final r in residues) r.toJson()],
  };

  static HarvestLot fromJson(Map<String, Object?> j) => HarvestLot(
    id: _str(j['id']),
    code: _str(j['code']),
    date: _str(j['date']),
    harvested: j['harvested'] == true,
    buyer: _str(j['buyer']),
    market: _str(j['market']),
    notes: _str(j['notes']),
    residues: [for (final m in _maps(j['residues'])) ResidueResult.fromJson(m)],
  );
}

/// One crop cycle on one plot: the unit a spray diary is kept for.
class Block {
  Block({
    required this.id,
    required this.name,
    required this.crop,
    required this.areaMilli,
    this.areaUnit = AreaUnit.acre,
    this.variety = '',
    this.season = '',
    this.prohibited = const [],
    this.applications = const [],
    this.lots = const [],
  }) {
    _require(id.isNotEmpty, 'Block needs an id');
    _require(name.trim().isNotEmpty, 'Enter the block / plot name');
    _require(crop.trim().isNotEmpty, 'Enter the crop');
    _require(areaMilli > 0, 'Enter the block area');
  }

  final String id;
  final String name;
  final String crop;
  final String variety;
  final String season;
  final int areaMilli;
  final AreaUnit areaUnit;

  /// Active ingredients the buyer does not accept on this crop.
  final List<String> prohibited;

  /// Kept oldest first.
  final List<Application> applications;

  /// Kept by date.
  final List<HarvestLot> lots;

  String get title =>
      variety.isEmpty ? '$name · $crop' : '$name · $crop ($variety)';

  Block copyWith({
    String? name,
    String? crop,
    String? variety,
    String? season,
    int? areaMilli,
    AreaUnit? areaUnit,
    List<String>? prohibited,
    List<Application>? applications,
    List<HarvestLot>? lots,
  }) => Block(
    id: id,
    name: name ?? this.name,
    crop: crop ?? this.crop,
    variety: variety ?? this.variety,
    season: season ?? this.season,
    areaMilli: areaMilli ?? this.areaMilli,
    areaUnit: areaUnit ?? this.areaUnit,
    prohibited: prohibited ?? this.prohibited,
    applications: _sortedApps(applications ?? this.applications),
    lots: _sortedLots(lots ?? this.lots),
  );

  HarvestLot lot(String lotId) => lots.firstWhere(
    (l) => l.id == lotId,
    orElse: () => throw const DiaryException('That lot no longer exists'),
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'crop': crop,
    'variety': variety,
    'season': season,
    'area': areaMilli,
    'areaUnit': areaUnit.name,
    'prohibited': prohibited,
    'applications': [for (final a in applications) a.toJson()],
    'lots': [for (final l in lots) l.toJson()],
  };

  static Block fromJson(Map<String, Object?> j) => Block(
    id: _str(j['id']),
    name: _str(j['name']),
    crop: _str(j['crop']),
    variety: _str(j['variety']),
    season: _str(j['season']),
    areaMilli: _intOrNull(j['area']) ?? 0,
    areaUnit: AreaUnit.byName(j['areaUnit'] as String?),
    prohibited: _strList(j['prohibited']),
    applications: _sortedApps([
      for (final m in _maps(j['applications'])) Application.fromJson(m),
    ]),
    lots: _sortedLots([
      for (final m in _maps(j['lots'])) HarvestLot.fromJson(m),
    ]),
  );
}

List<Application> _sortedApps(List<Application> a) => List.of(a)
  ..sort((x, y) {
    final c = x.date.compareTo(y.date);
    return c != 0 ? c : x.id.compareTo(y.id);
  });
List<HarvestLot> _sortedLots(List<HarvestLot> l) => List.of(l)
  ..sort((x, y) {
    final c = x.date.compareTo(y.date);
    return c != 0 ? c : x.id.compareTo(y.id);
  });

/// Everything on the phone.
class Book {
  const Book({
    this.grower = '',
    this.gapId = '',
    this.operator = '',
    this.areaUnit = AreaUnit.acre,
    this.prohibited = const [],
    this.products = const [],
    this.blocks = const [],
  });

  static const Book empty = Book();

  /// Grower, FPO or packhouse name printed on reports.
  final String grower;

  /// GAP / exporter registration as declared (GGN, PhilGAP, farm
  /// registration). Recorded, never verified.
  final String gapId;

  /// Filled in on new sprays.
  final String operator;
  final AreaUnit areaUnit;

  /// Copied onto new blocks.
  final List<String> prohibited;
  final List<Product> products;
  final List<Block> blocks;

  Book _copy({
    String? grower,
    String? gapId,
    String? operator,
    AreaUnit? areaUnit,
    List<String>? prohibited,
    List<Product>? products,
    List<Block>? blocks,
  }) => Book(
    grower: grower ?? this.grower,
    gapId: gapId ?? this.gapId,
    operator: operator ?? this.operator,
    areaUnit: areaUnit ?? this.areaUnit,
    prohibited: prohibited ?? this.prohibited,
    products: products ?? this.products,
    blocks: blocks ?? this.blocks,
  );

  Book withSettings({
    required String grower,
    required String gapId,
    required String operator,
    required AreaUnit areaUnit,
    required List<String> prohibited,
  }) => _copy(
    grower: grower.trim(),
    gapId: gapId.trim(),
    operator: operator.trim(),
    areaUnit: areaUnit,
    prohibited: prohibited,
  );

  Product product(String id) => products.firstWhere(
    (p) => p.id == id,
    orElse: () => throw const DiaryException('That product no longer exists'),
  );

  Block block(String id) => blocks.firstWhere(
    (b) => b.id == id,
    orElse: () => throw const DiaryException('That block no longer exists'),
  );

  /// Adds [p], or replaces the product with its id. Sprays already logged
  /// keep the copy they were logged with.
  Book putProduct(Product p) {
    _require(
      !products.any((o) => o.id != p.id && norm(o.name) == norm(p.name)),
      'A product called ${p.name} is already in the list',
    );
    final exists = products.any((o) => o.id == p.id);
    final next = exists
        ? [for (final o in products) o.id == p.id ? p : o]
        : [...products, p];
    next.sort((a, b) => norm(a.name).compareTo(norm(b.name)));
    return _copy(products: next);
  }

  Book removeProduct(String id) =>
      _copy(products: products.where((p) => p.id != id).toList());

  Book putBlock(Block b) {
    final exists = blocks.any((o) => o.id == b.id);
    return _copy(
      blocks: exists
          ? [for (final o in blocks) o.id == b.id ? b : o]
          : [b, ...blocks],
    );
  }

  Book removeBlock(String id) =>
      _copy(blocks: blocks.where((b) => b.id != id).toList());

  Book _onBlock(String blockId, Block Function(Block) f) =>
      putBlock(f(block(blockId)));

  Book putApplication(String blockId, Application a) => _onBlock(
    blockId,
    (b) => b.copyWith(
      applications: [...b.applications.where((o) => o.id != a.id), a],
    ),
  );

  Book removeApplication(String blockId, String appId) => _onBlock(
    blockId,
    (b) => b.copyWith(
      applications: b.applications.where((a) => a.id != appId).toList(),
    ),
  );

  Book putLot(String blockId, HarvestLot l) => _onBlock(blockId, (b) {
    _require(
      !b.lots.any((o) => o.id != l.id && norm(o.code) == norm(l.code)),
      'Lot ${l.code} already exists on this block',
    );
    return b.copyWith(lots: [...b.lots.where((o) => o.id != l.id), l]);
  });

  Book removeLot(String blockId, String lotId) => _onBlock(
    blockId,
    (b) => b.copyWith(lots: b.lots.where((l) => l.id != lotId).toList()),
  );

  Book putResidue(String blockId, String lotId, ResidueResult r) =>
      _onBlock(blockId, (b) {
        final l = b.lot(lotId);
        return b.copyWith(
          lots: [
            for (final o in b.lots)
              o.id == lotId
                  ? l.copyWith(
                      residues: [...l.residues.where((x) => x.id != r.id), r],
                    )
                  : o,
          ],
        );
      });

  Book removeResidue(String blockId, String lotId, String resultId) =>
      _onBlock(blockId, (b) {
        final l = b.lot(lotId);
        return b.copyWith(
          lots: [
            for (final o in b.lots)
              o.id == lotId
                  ? l.copyWith(
                      residues: l.residues
                          .where((x) => x.id != resultId)
                          .toList(),
                    )
                  : o,
          ],
        );
      });

  Map<String, Object?> toJson() => {
    'version': 1,
    'grower': grower,
    'gapId': gapId,
    'operator': operator,
    'areaUnit': areaUnit.name,
    'prohibited': prohibited,
    'products': [for (final p in products) p.toJson()],
    'blocks': [for (final b in blocks) b.toJson()],
  };

  /// Throws [FormatException] for anything that is not a diary this app
  /// wrote, so the caller can set it aside instead of overwriting it.
  static Book fromJson(Object? json) {
    if (json is! Map) throw const FormatException('Not a spray diary');
    final j = json.cast<String, Object?>();
    try {
      return Book(
        grower: _str(j['grower']),
        gapId: _str(j['gapId']),
        operator: _str(j['operator']),
        areaUnit: AreaUnit.byName(j['areaUnit'] as String?),
        prohibited: _strList(j['prohibited']),
        products: [for (final m in _maps(j['products'])) Product.fromJson(m)],
        blocks: [for (final m in _maps(j['blocks'])) Block.fromJson(m)],
      );
    } on DiaryException catch (e) {
      throw FormatException('Stored diary is damaged: ${e.message}');
    } on TypeError {
      throw const FormatException('Stored diary is damaged');
    }
  }
}

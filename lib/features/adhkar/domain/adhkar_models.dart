/// Domain models for the offline-first Adhkar library.
///
/// Kept independent of Flutter widgets and persistence frameworks.
class AdhkarCategorySpec {
  const AdhkarCategorySpec({
    required this.id,
    required this.nameAr,
    required this.nameEn,
  });

  final String id;
  final String nameAr;
  final String nameEn;
}

class AdhkarSeedEntry {
  const AdhkarSeedEntry({
    required this.id,
    required this.categoryId,
    required this.categoryAr,
    required this.categoryEn,
    required this.textAr,
    required this.target,
    required this.sourceReference,
    required this.openDuaEntryId,
    required this.openDuaChapterId,
    required this.hisnReferenceNumber,
    required this.order,
    required this.reviewStatus,
    required this.sourceDataset,
    required this.sourceVersion,
  });

  final String id;
  final String categoryId;
  final String categoryAr;
  final String categoryEn;
  final String textAr;
  final int target;
  final String sourceReference;
  final String openDuaEntryId;
  final String openDuaChapterId;
  final String hisnReferenceNumber;
  final int order;
  final String reviewStatus;
  final String sourceDataset;
  final String sourceVersion;
}

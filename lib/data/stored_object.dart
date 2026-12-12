/// Base class of every record that lives in the SQLite database.
///
/// It replaces Hive's `HiveObject`: a record that came from (or was added to)
/// a table can call [save] after its fields changed, or [delete] to remove
/// itself. A record that is not stored (for example a `copy()` kept for
/// "Undo") throws when saved, exactly like HiveObject did.
abstract class StoredObject {
  /// Row key inside its table (the `seq` column). Null while not stored.
  /// Internal: set by [StoredTable] implementations only.
  int? key;

  /// The table that owns this record. Internal.
  StoredTable? table;

  /// True while the record is stored in a table.
  bool get isStored => table != null && key != null;

  /// Writes the current field values to the database.
  Future<void> save() {
    final t = table;
    if (t == null || key == null) {
      throw StateError('This object is not stored in the database.');
    }
    return t.saveObject(this);
  }

  /// Removes the record from the database.
  Future<void> delete() {
    final t = table;
    if (t == null || key == null) {
      throw StateError('This object is not stored in the database.');
    }
    return t.deleteObject(this);
  }
}

/// What [StoredObject] needs from the table that owns it.
abstract class StoredTable {
  Future<void> saveObject(StoredObject object);
  Future<void> deleteObject(StoredObject object);
}

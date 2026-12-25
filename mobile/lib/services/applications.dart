import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const applicationStatuses = [
  'Saved',
  'Preparing',
  'Submitted',
  'Accepted',
  'Rejected',
];

CollectionReference<Map<String, dynamic>> applicationsRef(String uid) =>
    FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('applications');
DocumentReference<Map<String, dynamic>> applicationRef(
  String uid,
  String sid,
) => applicationsRef(uid).doc(sid);

typedef ApplicationRecords = ({
  Map<String, Map<String, dynamic>> records,
  bool confirmed,
});

ApplicationRecords _readRecords(QuerySnapshot<Map<String, dynamic>> snapshot) =>
    (
      records: {
        for (final doc in snapshot.docs) doc.id: {...doc.data(), 'id': doc.id},
      },
      confirmed:
          !snapshot.metadata.isFromCache && !snapshot.metadata.hasPendingWrites,
    );

final applicationsProvider = StreamProvider.autoDispose
    .family<ApplicationRecords, String>(
      (ref, uid) =>
          applicationsRef(uid)
              .snapshots(includeMetadataChanges: true)
              .map(_readRecords),
    );
final trackedCatalogProvider = StreamProvider.autoDispose
    .family<ApplicationRecords, String>(
      (ref, uid) => FirebaseFirestore.instance
          .collection('scholarships')
          .snapshots(includeMetadataChanges: true)
          .map(_readRecords),
    );

bool isPreparing(Map<String, dynamic> application) =>
    ['Saved', 'Preparing'].contains(application['status']);

Map<String, int> applicationCounts(Iterable<Map<String, dynamic>> records) => {
  for (final status in applicationStatuses)
    status: records.where((record) => record['status'] == status).length,
};

void requireOwner(String uid) {
  if (FirebaseAuth.instance.currentUser?.uid != uid) {
    throw StateError('Sign in again.');
  }
}

Future<void> updateApplication(
  String uid,
  String sid,
  Map<String, dynamic> changes, {
  bool createIfMissing = true,
}) async {
  requireOwner(uid);
  final doc = applicationRef(uid, sid);
  await FirebaseFirestore.instance.runTransaction((transaction) async {
    requireOwner(uid);
    final old = await transaction.get(doc);
    if (!old.exists && !createIfMissing) {
      throw StateError('This application was removed.');
    }
    if (old.exists && changes.isEmpty) return;
    transaction.set(doc, {
      if (!old.exists) ...{
        'scholarshipId': sid,
        'status': 'Saved',
        'completedDocumentIds': <String>[],
        'notes': '',
        'sopDraft': null,
        'createdAt': FieldValue.serverTimestamp(),
      },
      ...changes,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  });
}

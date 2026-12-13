/// Typed Firestore references and the signed-in user id.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotSignedInException implements Exception {
  @override
  String toString() => 'You must be signed in.';
}

class FirestoreRefs {
  FirestoreRefs({FirebaseFirestore? db, FirebaseAuth? auth})
      : db = db ?? FirebaseFirestore.instance,
        auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final FirebaseAuth auth;

  String get uid {
    final u = auth.currentUser;
    if (u == null) throw NotSignedInException();
    return u.uid;
  }

  DocumentReference<Map<String, dynamic>> user([String? id]) => db.collection('users').doc(id ?? uid);
  DocumentReference<Map<String, dynamic>> goals() => user().collection('goals').doc('current');
  CollectionReference<Map<String, dynamic>> foodLogs() => user().collection('foodLogs');
  CollectionReference<Map<String, dynamic>> summaries() => user().collection('dailySummaries');
  DocumentReference<Map<String, dynamic>> summary(String date) => summaries().doc(date);
  CollectionReference<Map<String, dynamic>> weightEntries() => user().collection('weightEntries');
  CollectionReference<Map<String, dynamic>> recipes() => user().collection('recipes');
  CollectionReference<Map<String, dynamic>> customFoods() => user().collection('customFoods');
  CollectionReference<Map<String, dynamic>> favorites() => user().collection('favorites');
  CollectionReference<Map<String, dynamic>> recentFoods() => user().collection('recentFoods');
  CollectionReference<Map<String, dynamic>> images() => user().collection('images');
  CollectionReference<Map<String, dynamic>> foods() => db.collection('foods');

  /// Every subcollection under users/{uid}; used by account deletion.
  List<CollectionReference<Map<String, dynamic>>> allUserCollections() => [
        foodLogs(),
        summaries(),
        weightEntries(),
        recipes(),
        customFoods(),
        favorites(),
        recentFoods(),
        images(),
        user().collection('goals'),
      ];
}

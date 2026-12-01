/// Avatar and meal photos without Cloud Storage (Spark plan).
///
/// Photos are resized to at most 480 px on the long side and JPEG-compressed
/// until they fit in ~150 KB, then stored as base64 in
/// users/{uid}/images/{id}. Logs, recipes and the profile reference them by id
/// (photoId).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'firestore_refs.dart';

enum ImageKind { avatar, meal, recipe }

class ImageTooLargeException implements Exception {
  @override
  String toString() => 'That photo could not be made small enough. Try another one.';
}

/// Max JPEG bytes; base64 adds ~33%, staying under the rules' 200,000-char limit.
const maxImageBytes = 150 * 1024;

class CompressedImage {
  const CompressedImage(this.bytes, this.width, this.height);
  final Uint8List bytes;
  final int width;
  final int height;
}

/// Pure function (runs in a background isolate via [compute]).
/// Returns null if the bytes are not a decodable image.
CompressedImage? compressForFirestore(Uint8List input) {
  final decoded = img.decodeImage(input);
  if (decoded == null) return null;
  var image = img.bakeOrientation(decoded); // respect EXIF rotation from phone cameras

  for (final maxSide in [480, 360, 240]) {
    if (image.width > maxSide || image.height > maxSide) {
      image = image.width >= image.height
          ? img.copyResize(image, width: maxSide, interpolation: img.Interpolation.average)
          : img.copyResize(image, height: maxSide, interpolation: img.Interpolation.average);
    }
    for (final quality in [80, 70, 60, 50, 40]) {
      final jpg = img.encodeJpg(image, quality: quality);
      if (jpg.lengthInBytes <= maxImageBytes) return CompressedImage(jpg, image.width, image.height);
    }
  }
  return null;
}

class ImageService {
  ImageService([FirestoreRefs? refs]) : refs = refs ?? FirestoreRefs();
  final FirestoreRefs refs;

  static final Map<String, Uint8List> _memoryCache = {};

  /// Compresses and saves a photo; returns its image id (use as photoId).
  Future<String> saveImage(Uint8List bytes, ImageKind kind) async {
    final c = await compute(compressForFirestore, bytes);
    if (c == null) throw ImageTooLargeException();
    final ref = refs.images().doc();
    await ref.set({
      'kind': kind.name,
      'mimeType': 'image/jpeg',
      'data': base64Encode(c.bytes),
      'width': c.width,
      'height': c.height,
      'createdAt': FieldValue.serverTimestamp(),
    });
    _memoryCache[ref.id] = c.bytes;
    return ref.id;
  }

  /// JPEG bytes for Image.memory(...), cached in memory after the first read.
  Future<Uint8List?> loadImage(String imageId) async {
    final cached = _memoryCache[imageId];
    if (cached != null) return cached;
    final snap = await refs.images().doc(imageId).get();
    final data = snap.data()?['data'];
    if (data is! String) return null;
    final bytes = base64Decode(data);
    if (_memoryCache.length > 100) _memoryCache.remove(_memoryCache.keys.first);
    _memoryCache[imageId] = bytes;
    return bytes;
  }

  Future<void> deleteImage(String imageId) async {
    _memoryCache.remove(imageId);
    await refs.images().doc(imageId).delete();
  }

  /// Replaces the profile avatar and deletes the previous one.
  Future<String> setAvatar(Uint8List bytes) async {
    final oldId = (await refs.user().get()).data()?['photoId'] as String?;
    final newId = await saveImage(bytes, ImageKind.avatar);
    await refs.user().update({'photoId': newId});
    if (oldId != null) {
      try {
        await deleteImage(oldId);
      } catch (e) {
        debugPrint('ImageService: old avatar not deleted: $e');
      }
    }
    return newId;
  }

  Future<void> removeAvatar() async {
    final oldId = (await refs.user().get()).data()?['photoId'] as String?;
    await refs.user().update({'photoId': null});
    if (oldId != null) await deleteImage(oldId);
  }
}
